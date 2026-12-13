//! voidline-portal: Voidline's own question before an app may control the
//! computer (RemoteDesktop portal), in front of xdg-desktop-portal-luminous.
//!
//! xdg-desktop-portal talks to this service as if it were the portal
//! backend. Every call is passed through to luminous unchanged, byte for byte
//! with its file descriptors, and luminous's signals come back the same way.
//! Only RemoteDesktop.CreateSession is held first: the running Voidline shell
//! shows its dialog ("remote" IPC target), and the call only goes on when
//! you allow it. Without an answer, or without the shell, the answer is no.
//!
//! luminous's own prompt is switched off in its config.toml by install.sh,
//! because this one replaces it.

use futures_util::StreamExt;
use std::collections::HashMap;
use std::num::NonZeroU32;
use std::sync::atomic::{AtomicU32, Ordering};
use std::sync::{Arc, Mutex};
use std::time::Duration;
use tokio::sync::oneshot;
use zbus::message::{Message, Type};
use zbus::zvariant::{OwnedFd, OwnedObjectPath, OwnedValue};
use zbus::{Connection, MatchRule, MessageStream};

fn shell_dir() -> std::path::PathBuf {
    let base = std::env::var_os("XDG_CONFIG_HOME").filter(|p| !p.is_empty())
        .map(std::path::PathBuf::from)
        .unwrap_or_else(|| std::path::PathBuf::from(std::env::var_os("HOME").unwrap_or_default()).join(".config"));
    base.join("quickshell/voidline")
}

const NAME: &str = "org.freedesktop.impl.portal.desktop.voidline";
const LUMINOUS: &str = "org.freedesktop.impl.portal.desktop.luminous";
const REMOTE: &str = "org.freedesktop.impl.portal.RemoteDesktop";
// How long the dialog may stay open before the answer is no.
const WAIT: Duration = Duration::from_secs(120);

type Waiting = Arc<Mutex<HashMap<NonZeroU32, oneshot::Sender<Message>>>>;

fn log(text: &str) {
    eprintln!("voidline-portal: {text}");
}

/// The body of `msg` as raw bytes, signature and duplicated descriptors.
fn raw(msg: &Message) -> zbus::Result<(Vec<u8>, String, Vec<OwnedFd>)> {
    let body = msg.body();
    let data = body.data();
    let mut fds = Vec::new();
    for fd in data.fds() {
        fds.push(OwnedFd::from(fd.try_to_owned()?));
    }
    Ok((data.bytes().to_vec(), body.signature().to_string(), fds))
}

/// Passes one call on to luminous and waits for its answer.
async fn forward(back: &Connection, waiting: &Waiting, call: &Message) -> zbus::Result<Message> {
    let h = call.header();
    let path = h.path().ok_or(zbus::Error::MissingField)?.to_owned();
    let member = h.member().ok_or(zbus::Error::MissingField)?.to_owned();
    let mut builder = Message::method_call(path, member)?.destination(LUMINOUS)?;
    if let Some(iface) = h.interface() {
        builder = builder.interface(iface.to_owned())?;
    }
    let (bytes, sig, fds) = raw(call)?;
    // SAFETY: the bytes, signature and descriptors come unchanged from a
    // message the bus delivered, so they match each other.
    let msg = unsafe { builder.build_raw_body(&bytes, sig.as_str(), fds)? };
    let (tx, rx) = oneshot::channel();
    waiting.lock().unwrap().insert(msg.primary_header().serial_num(), tx);
    back.send(&msg).await?;
    rx.await.map_err(|_| zbus::Error::Failure("no answer from luminous".into()))
}

/// Sends luminous's answer (a return or an error) back to the caller.
async fn answer(front: &Connection, call: &Message, reply: &Message) -> zbus::Result<()> {
    let ch = call.header();
    let builder = match reply.message_type() {
        Type::Error => {
            let name = reply.header().error_name().map(|n| n.to_string())
                .unwrap_or_else(|| "org.freedesktop.DBus.Error.Failed".into());
            Message::error(&ch, name)?
        }
        _ => Message::method_return(&ch)?,
    };
    let (bytes, sig, fds) = raw(reply)?;
    // SAFETY: as in forward().
    let msg = unsafe { builder.build_raw_body(&bytes, sig.as_str(), fds)? };
    front.send(&msg).await
}

/// Asks the shell. The shell writes "allow" or "deny" into the file it is
/// given; no file in time, or no shell, means no.
async fn ask(app: &str) -> bool {
    static N: AtomicU32 = AtomicU32::new(0);
    let dir = std::env::var("XDG_RUNTIME_DIR").unwrap_or_else(|_| "/tmp".into());
    let file = format!("{dir}/voidline-remote-{}-{}", std::process::id(), N.fetch_add(1, Ordering::Relaxed));
    let _ = tokio::fs::remove_file(&file).await;
    let shown = tokio::process::Command::new("qs")
        .arg("-p").arg(shell_dir())
        .args(["ipc", "call", "remote", "ask", app, &file])
        .stdout(std::process::Stdio::null())
        .stderr(std::process::Stdio::null())
        .status()
        .await
        .map(|s| s.success())
        .unwrap_or(false);
    if !shown {
        log("the Voidline shell did not answer, so the request is refused");
        return false;
    }
    let deadline = tokio::time::Instant::now() + WAIT;
    while tokio::time::Instant::now() < deadline {
        if let Ok(text) = tokio::fs::read_to_string(&file).await {
            if !text.is_empty() {
                let _ = tokio::fs::remove_file(&file).await;
                return text.trim() == "allow";
            }
        }
        tokio::time::sleep(Duration::from_millis(150)).await;
    }
    // Too late: tell the shell to close the dialog.
    let _ = tokio::process::Command::new("qs")
        .arg("-p").arg(shell_dir())
        .args(["ipc", "call", "remote", "expire", &file])
        .status()
        .await;
    false
}

async fn handle(front: Connection, back: Connection, waiting: Waiting, call: Message) {
    let h = call.header();
    let iface = h.interface().map(|i| i.to_string()).unwrap_or_default();
    let member = h.member().map(|m| m.to_string()).unwrap_or_default();

    if iface == REMOTE && member == "CreateSession" {
        // (o handle, o session_handle, s app_id, a{sv} options)
        let app = call
            .body()
            .deserialize::<(OwnedObjectPath, OwnedObjectPath, String, HashMap<String, OwnedValue>)>()
            .map(|b| b.2)
            .unwrap_or_default();
        if !ask(&app).await {
            log(&format!("remote control refused for '{app}'"));
            // Response 1: the user cancelled.
            let none: HashMap<&str, OwnedValue> = HashMap::new();
            if let Err(e) = front.reply(&h, &(1u32, none)).await {
                log(&format!("could not answer: {e}"));
            }
            return;
        }
        log(&format!("remote control allowed for '{app}'"));
    }

    match forward(&back, &waiting, &call).await {
        Ok(reply) => {
            if let Err(e) = answer(&front, &call, &reply).await {
                log(&format!("could not pass the answer on: {e}"));
            }
        }
        Err(e) => {
            log(&format!("{iface}.{member} failed: {e}"));
            let _ = front
                .reply_error(&h, "org.freedesktop.DBus.Error.Failed", &format!("luminous: {e}"))
                .await;
        }
    }
}

#[tokio::main]
async fn main() -> zbus::Result<()> {
    // One connection serves xdg-desktop-portal, the other talks to luminous,
    // so luminous's answers and signals never mix with the calls to us.
    let front = zbus::connection::Builder::session()?.build().await?;
    let back = zbus::connection::Builder::session()?.build().await?;
    let waiting: Waiting = Arc::new(Mutex::new(HashMap::new()));

    // luminous's signals (Session.Closed, clipboard changes) are ours too.
    let rule = MatchRule::builder().msg_type(Type::Signal).sender(LUMINOUS)?.build();
    zbus::fdo::DBusProxy::new(&back).await?.add_match_rule(rule).await?;

    let mut from_luminous = MessageStream::from(&back);
    {
        let front = front.clone();
        let waiting = waiting.clone();
        tokio::spawn(async move {
            while let Some(Ok(msg)) = from_luminous.next().await {
                match msg.message_type() {
                    Type::MethodReturn | Type::Error => {
                        if let Some(serial) = msg.header().reply_serial() {
                            if let Some(tx) = waiting.lock().unwrap().remove(&serial) {
                                let _ = tx.send(msg);
                            }
                        }
                    }
                    Type::Signal => {
                        let h = msg.header();
                        if h.sender().map(|s| s.as_str() == "org.freedesktop.DBus").unwrap_or(true) {
                            continue;
                        }
                        let (Some(path), Some(iface), Some(member)) = (h.path(), h.interface(), h.member()) else { continue };
                        let built = Message::signal(path.to_owned(), iface.to_owned(), member.to_owned())
                            .and_then(|b| {
                                let (bytes, sig, fds) = raw(&msg)?;
                                // SAFETY: as in forward().
                                unsafe { b.build_raw_body(&bytes, sig.as_str(), fds) }
                            });
                        match built {
                            Ok(sig) => { let _ = front.send(&sig).await; }
                            Err(e) => log(&format!("could not pass a signal on: {e}")),
                        }
                    }
                    _ => {}
                }
            }
        });
    }

    // Start luminous now, so its first answer is not slow.
    let _ = back
        .call_method(Some(LUMINOUS), "/org/freedesktop/portal/desktop", Some("org.freedesktop.DBus.Peer"), "Ping", &())
        .await;

    let mut calls = MessageStream::from(&front);
    front.request_name(NAME).await?;
    log("ready");
    while let Some(Ok(msg)) = calls.next().await {
        if msg.message_type() != Type::MethodCall {
            continue;
        }
        tokio::spawn(handle(front.clone(), back.clone(), waiting.clone(), msg));
    }
    Ok(())
}
