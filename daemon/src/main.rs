//! voidlined: Voidline's background service.
//!
//! The shell connects to one Unix socket and hears, one JSON object per line:
//!   {"topic":"hello","version":"…"}                      on connecting
//!   {"topic":"network","available":…,"wifiEnabled":…,"type":"wifi|ethernet|","name":"…"}
//!   {"topic":"sys","cpu":0..1|null,"mt":kB,"ma":kB,"t":°C,"up":s}
//!   {"topic":"drives"}                                    a drive came or went (UDisks2)
//!   {"topic":"udev","subsystem":"hid|usb","action":"add|remove"}
//!   {"topic":"login","event":"sleep|lock"}                about to sleep, asked to lock
//!   {"topic":"changed","what":"steam|grid|engine"}       a scanned folder changed
//!   {"topic":"reply","id":n,"data":…}                    the answer to a request
//!   {"topic":"vpn","list":[{"name":…,"active":…}]}       VPN connections (NetworkManager)
//!   {"topic":"bt",…}                                     the pairing agent (bt.rs)
//!   {"topic":"bars","v":[…]}                             live audio bars (bars.rs)
//!   {"topic":"power","ct":°C,"gpu":{…}|null}             heat and graphics draw (power.rs)
//! and tells it, one JSON object per line:
//!   {"sys": ms}      read the system load every ms (at least 100), 0 to stop
//!   {"power": ms}    read heat and the graphics card's draw every ms, 0 to stop
//!   {"req":"steam|grid|engine|drives|displays","id":n}   scan the Steam
//!                    library, Steam's grid art, the Wallpaper Engine
//!                    backgrounds (scan.rs), drives (UDisks2) or monitors (ddc.rs)
//!   {"bt": true|false}          be (no longer) the Bluetooth pairing agent
//!   {"btAnswer": "yes|no|<code>"}   the answer to its question
//!   {"bars": true|false}        send (no longer) the audio bars
//!   {"ddc": {"bus": n, "value": v}}   set a monitor's brightness
//!   {"req":"qr","text":"…","id":n}   a QR code: {"size":n,"dark":"0101…"} (row by
//!                    row), for sharing a Wi-Fi network. The text is neither kept
//!                    nor logged.
//!
//! System load is read only while some client asks for it, as often as the
//! fastest asks. Everything else waits on events (D-Bus, kernel), it never
//! polls. Without NetworkManager, UDisks2 or logind those parts stay quiet.
//!
//! The socket is $XDG_RUNTIME_DIR/voidline/voidlined.sock, or the one systemd
//! hands over (socket activation, voidlined.socket).

mod bars;
mod bt;
mod ddc;
mod events;
mod folders;
mod power;
mod scan;
mod sys;

use std::collections::{BTreeMap, HashMap, HashSet};
use std::sync::atomic::{AtomicBool, Ordering};
use std::os::unix::fs::PermissionsExt;
use std::os::unix::io::FromRawFd;
use std::path::PathBuf;
use std::sync::{Arc, Mutex};

use serde_json::{json, Value};
use tokio::io::{AsyncBufReadExt, AsyncWriteExt, BufReader};
use tokio::net::{UnixListener, UnixStream};
use tokio::sync::{broadcast, mpsc, oneshot, watch};

pub const VERSION: &str = env!("CARGO_PKG_VERSION");

/// What every part of the service shares.
pub struct Hub {
    /// Lines for every client.
    pub events: broadcast::Sender<Arc<str>>,
    /// The latest network line, also sent to a client when it connects.
    pub network: watch::Sender<Arc<str>>,
    /// How often clients want the system load, and the power readings.
    pub sys: Rates,
    pub power: Rates,
    /// The folders the scans found, watched for changes.
    pub watcher: Mutex<folders::Watcher>,
    /// Lines that stay true until replaced (vpn, bt), sent to a client
    /// when it connects.
    retained: Mutex<BTreeMap<&'static str, Arc<str>>>,
    /// Clients that want the pairing agent, and the audio bars.
    bt_clients: Mutex<HashSet<u64>>,
    pub bt_want: watch::Sender<bool>,
    pub bt_answer: Mutex<Option<oneshot::Sender<String>>>,
    bars_clients: Mutex<HashSet<u64>>,
    pub bars_want: watch::Sender<bool>,
}

impl Hub {
    pub fn send(&self, v: Value) {
        let _ = self.events.send(line(&v));
    }
    /// Sends a line that stays true, if it changed.
    pub fn retain(&self, key: &'static str, v: Value) {
        let l = line(&v);
        let mut r = self.retained.lock().unwrap();
        if r.get(key) == Some(&l) { return; }
        r.insert(key, l.clone());
        let _ = self.events.send(l);
    }
    fn wants(set: &Mutex<HashSet<u64>>, flag: &watch::Sender<bool>, client: u64, on: bool) {
        let mut s = set.lock().unwrap();
        if on { s.insert(client); } else { s.remove(&client); }
        let any = !s.is_empty();
        flag.send_if_modified(|v| if *v != any { *v = any; true } else { false });
    }
}

/// How often each client wants a reading (ms, 0 = not at all), and the
/// fastest of those, which the reader follows.
pub struct Rates {
    each: Mutex<HashMap<u64, u64>>,
    pub fastest: watch::Sender<u64>,
}
impl Rates {
    fn new() -> Rates { Rates { each: Mutex::default(), fastest: watch::channel(0).0 } }
    fn set(&self, client: u64, ms: u64) {
        let mut r = self.each.lock().unwrap();
        if ms == 0 { r.remove(&client); } else { r.insert(client, ms.max(100)); }
        let fastest = r.values().copied().min().unwrap_or(0);
        self.fastest.send_if_modified(|v| if *v != fastest { *v = fastest; true } else { false });
    }
}

/// The answer to a request, or null.
async fn answer(what: String) -> (Value, scan::Watch) {
    let blocking: fn() -> (Value, scan::Watch) = match what.as_str() {
        "steam" => scan::steam,
        "grid" => scan::grid,
        "engine" => scan::engine,
        "displays" => || (ddc::displays(), Vec::new()),
        "drives" => return (events::drives().await, Vec::new()),
        _ => return (Value::Null, Vec::new()),
    };
    // Disk and cable work, off the thread that serves the clients.
    tokio::task::spawn_blocking(blocking).await.unwrap_or((Value::Null, Vec::new()))
}

/// A QR code (medium error correction) as rows of 0 and 1, or null when the
/// text does not fit.
// `ec`: error correction L, M (default), Q or H; H leaves room for a
// symbol drawn over the middle.
fn qr(text: &str, ec: &str) -> Value {
    let level = match ec { "L" => qrcode::EcLevel::L, "Q" => qrcode::EcLevel::Q, "H" => qrcode::EcLevel::H, _ => qrcode::EcLevel::M };
    match qrcode::QrCode::with_error_correction_level(text.as_bytes(), level) {
        Ok(code) => {
            let dark: String = code.to_colors().iter().map(|c| if *c == qrcode::Color::Dark { '1' } else { '0' }).collect();
            json!({ "size": code.width(), "dark": dark })
        }
        Err(_) => Value::Null,
    }
}

pub fn line(v: &Value) -> Arc<str> {
    let mut s = v.to_string();
    s.push('\n');
    s.into()
}

fn socket_path() -> PathBuf {
    let base = std::env::var_os("XDG_RUNTIME_DIR").map(PathBuf::from)
        .unwrap_or_else(|| PathBuf::from(format!("/tmp/voidline-{}", unsafe { libc::getuid() })));
    base.join("voidline").join("voidlined.sock")
}

/// The socket systemd opened for us, or one of our own. `None` as the path
/// when systemd owns it (then it is not ours to remove).
fn listen() -> std::io::Result<(UnixListener, Option<PathBuf>)> {
    let ours = std::env::var("LISTEN_PID").ok().and_then(|p| p.parse::<u32>().ok()) == Some(std::process::id());
    let fds = std::env::var("LISTEN_FDS").ok().and_then(|n| n.parse::<i32>().ok()).unwrap_or(0);
    if ours && fds >= 1 {
        let l = unsafe { std::os::unix::net::UnixListener::from_raw_fd(3) };
        l.set_nonblocking(true)?;
        return Ok((UnixListener::from_std(l)?, None));
    }
    let path = socket_path();
    // The folder is shared with other parts of Voidline (the Wallpaper
    // Engine frames): made private only if it is new; the socket is 0600.
    if let Some(dir) = path.parent() {
        if !dir.exists() {
            std::fs::create_dir_all(dir)?;
            let _ = std::fs::set_permissions(dir, std::fs::Permissions::from_mode(0o700));
        }
    }
    if path.exists() {
        if std::os::unix::net::UnixStream::connect(&path).is_ok() {
            eprintln!("voidlined is already running at {}", path.display());
            std::process::exit(0);
        }
        std::fs::remove_file(&path)?;
    }
    let l = UnixListener::bind(&path)?;
    std::fs::set_permissions(&path, std::fs::Permissions::from_mode(0o600))?;
    Ok((l, Some(path)))
}

async fn client(hub: Arc<Hub>, id: u64, stream: UnixStream) {
    let (read, mut write) = stream.into_split();
    let mut events = hub.events.subscribe();
    let hello = line(&json!({ "topic": "hello", "version": VERSION }));
    let net = hub.network.borrow().clone();
    if write.write_all(hello.as_bytes()).await.is_err() { return; }
    if !net.is_empty() && write.write_all(net.as_bytes()).await.is_err() { return; }
    let kept: Vec<Arc<str>> = hub.retained.lock().unwrap().values().cloned().collect();
    for l in kept { if write.write_all(l.as_bytes()).await.is_err() { return; } }
    let bars_on = Arc::new(AtomicBool::new(false));

    // Answers for this client only.
    let (reply, mut replies) = mpsc::unbounded_channel::<Arc<str>>();
    let asks = {
        let (hub, bars_on) = (hub.clone(), bars_on.clone());
        async move {
            let mut lines = BufReader::new(read).lines();
            while let Ok(Some(l)) = lines.next_line().await {
                let Ok(v) = serde_json::from_str::<Value>(&l) else { continue };
                if let Some(ms) = v.get("sys").and_then(Value::as_u64) { hub.sys.set(id, ms); }
                if let Some(ms) = v.get("power").and_then(Value::as_u64) { hub.power.set(id, ms); }
                if let Some(on) = v.get("bt").and_then(Value::as_bool) { Hub::wants(&hub.bt_clients, &hub.bt_want, id, on); }
                if let Some(on) = v.get("bars").and_then(Value::as_bool) {
                    bars_on.store(on, Ordering::Relaxed);
                    Hub::wants(&hub.bars_clients, &hub.bars_want, id, on);
                }
                if let Some(a) = v.get("btAnswer").and_then(Value::as_str) {
                    if let Some(tx) = hub.bt_answer.lock().unwrap().take() { let _ = tx.send(a.to_string()); }
                }
                if let Some(d) = v.get("ddc") {
                    if let (Some(bus), Some(value)) = (d.get("bus").and_then(Value::as_u64), d.get("value").and_then(Value::as_u64)) {
                        ddc::set_soon(bus as u32, value.min(u16::MAX as u64) as u16);
                    }
                }
                if v.get("req").and_then(Value::as_str) == Some("qr") {
                    let n = v.get("id").cloned().unwrap_or(Value::Null);
                    let data = v.get("text").and_then(Value::as_str)
                        .map(|t| qr(t, v.get("ec").and_then(Value::as_str).unwrap_or("M"))).unwrap_or(Value::Null);
                    let _ = reply.send(line(&json!({ "topic": "reply", "id": n, "data": data })));
                    continue;
                }
                if let Some(what) = v.get("req").and_then(Value::as_str) {
                    let (hub, reply, n, what) = (hub.clone(), reply.clone(), v.get("id").cloned().unwrap_or(Value::Null), what.to_string());
                    tokio::spawn(async move {
                        let (data, found) = answer(what).await;
                        hub.watcher.lock().unwrap().add(&found);
                        let _ = reply.send(line(&json!({ "topic": "reply", "id": n, "data": data })));
                    });
                }
            }
        }
    };
    let tells = async move {
        loop {
            let l = tokio::select! {
                got = events.recv() => match got {
                    // The audio bars only to those who asked for them.
                    Ok(l) if !bars_on.load(Ordering::Relaxed) && l.contains("\"topic\":\"bars\"") => continue,
                    Ok(l) => l,
                    Err(broadcast::error::RecvError::Lagged(_)) => continue,
                    Err(_) => break,
                },
                Some(l) = replies.recv() => l,
            };
            if write.write_all(l.as_bytes()).await.is_err() { break }
        }
    };
    tokio::select! { _ = asks => {}, _ = tells => {} }
    hub.sys.set(id, 0);
    hub.power.set(id, 0);
    Hub::wants(&hub.bt_clients, &hub.bt_want, id, false);
    Hub::wants(&hub.bars_clients, &hub.bars_want, id, false);
}

#[tokio::main(flavor = "current_thread")]
async fn main() {
    if std::env::args().any(|a| a == "--version" || a == "-V") {
        println!("voidlined {VERSION}");
        return;
    }
    let (listener, own) = match listen() {
        Ok(l) => l,
        Err(e) => { eprintln!("voidlined: cannot open the socket: {e}"); std::process::exit(1) }
    };
    let (events, _) = broadcast::channel(256);
    let (network, _) = watch::channel(Arc::<str>::from(""));
    let hub = Arc::new(Hub {
        events, network, sys: Rates::new(), power: Rates::new(), watcher: Mutex::default(),
        retained: Mutex::default(), bt_clients: Mutex::default(), bt_want: watch::channel(false).0,
        bt_answer: Mutex::new(None), bars_clients: Mutex::default(), bars_want: watch::channel(false).0,
    });

    tokio::spawn(sys::run(hub.clone()));
    tokio::spawn(power::run(hub.clone()));
    tokio::spawn(events::uevents(hub.clone()));
    tokio::spawn(events::system_bus(hub.clone()));
    tokio::spawn(folders::run(hub.clone()));
    tokio::spawn(bt::run(hub.clone()));
    tokio::spawn(bars::run(hub.clone()));

    let mut term = tokio::signal::unix::signal(tokio::signal::unix::SignalKind::terminate()).unwrap();
    let mut int = tokio::signal::unix::signal(tokio::signal::unix::SignalKind::interrupt()).unwrap();
    let mut next = 0u64;
    loop {
        tokio::select! {
            got = listener.accept() => if let Ok((s, _)) = got {
                next += 1;
                tokio::spawn(client(hub.clone(), next, s));
            },
            _ = term.recv() => break,
            _ = int.recv() => break,
        }
    }
    if let Some(p) = own { let _ = std::fs::remove_file(p); }
}
