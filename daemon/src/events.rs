//! Events: devices from the kernel, and network, drives and the session from
//! the system bus. Nothing here polls.

use std::collections::HashMap;
use std::os::fd::{AsRawFd, FromRawFd, OwnedFd};
use std::sync::Arc;
use std::time::Duration;

use futures_util::{FutureExt, StreamExt};
use serde_json::{json, Value};
use tokio::io::unix::AsyncFd;
use zbus::zvariant::{OwnedObjectPath, OwnedValue};
use zbus::{Connection, MatchRule, MessageStream};

use crate::{line, Hub};

// ---- devices: the kernel's uevents ------------------------------------------------------

fn uevent_socket() -> std::io::Result<OwnedFd> {
    unsafe {
        let fd = libc::socket(libc::AF_NETLINK, libc::SOCK_DGRAM | libc::SOCK_CLOEXEC | libc::SOCK_NONBLOCK,
            libc::NETLINK_KOBJECT_UEVENT);
        if fd < 0 { return Err(std::io::Error::last_os_error()) }
        let fd = OwnedFd::from_raw_fd(fd);
        let mut addr: libc::sockaddr_nl = std::mem::zeroed();
        addr.nl_family = libc::AF_NETLINK as u16;
        addr.nl_groups = 1; // the kernel's own messages
        let r = libc::bind(fd.as_raw_fd(), &addr as *const _ as *const libc::sockaddr,
            std::mem::size_of::<libc::sockaddr_nl>() as u32);
        if r < 0 { return Err(std::io::Error::last_os_error()) }
        Ok(fd)
    }
}

/// Tablets and Stream Decks plugged in or out: hid and usb devices added or
/// removed (the shell waits a moment, then looks again).
pub async fn uevents(hub: Arc<Hub>) {
    let sock = match uevent_socket() {
        Ok(fd) => fd,
        Err(e) => { eprintln!("voidlined: no device events: {e}"); return }
    };
    // Safe: the socket is ours alone and stays open for as long as `fd` lives.
    let fd = match unsafe { AsyncFd::register(sock) } {
        Ok(fd) => fd,
        Err(_) => { eprintln!("voidlined: no device events: cannot watch the socket"); return }
    };
    let mut buf = vec![0u8; 16384];
    loop {
        let Ok(mut ready) = fd.readable().await else { return };
        let n = unsafe { libc::recv(fd.get_ref().as_raw_fd(), buf.as_mut_ptr() as *mut libc::c_void, buf.len(), 0) };
        if n < 0 {
            let e = std::io::Error::last_os_error();
            if e.kind() == std::io::ErrorKind::WouldBlock { ready.clear_ready(); }
            continue;
        }
        let (mut action, mut subsystem) = ("", "");
        let msg = &buf[..n as usize];
        for part in msg.split(|b| *b == 0) {
            let Ok(s) = std::str::from_utf8(part) else { continue };
            if let Some(v) = s.strip_prefix("ACTION=") { action = v }
            else if let Some(v) = s.strip_prefix("SUBSYSTEM=") { subsystem = v }
        }
        if matches!(action, "add" | "remove") && matches!(subsystem, "hid" | "usb") {
            hub.send(json!({ "topic": "udev", "subsystem": subsystem, "action": action }));
        }
    }
}

// ---- the system bus --------------------------------------------------------------------

const NM: &str = "org.freedesktop.NetworkManager";
const NM_PATH: &str = "/org/freedesktop/NetworkManager";

async fn get(conn: &Connection, dest: &str, path: &str, iface: &str, prop: &str) -> zbus::Result<OwnedValue> {
    let p = zbus::fdo::PropertiesProxy::builder(conn).destination(dest.to_owned())?.path(path.to_owned())?
        .cache_properties(zbus::proxy::CacheProperties::No).build().await?;
    Ok(p.get(zbus::names::InterfaceName::try_from(iface.to_owned())?, prop).await?)
}

/// As `nmcli`: NetworkManager running, Wi-Fi on, and the connection in use
/// (cable before Wi-Fi), by its name.
async fn network_state(conn: &Connection) -> serde_json::Value {
    let Ok(wifi) = get(conn, NM, NM_PATH, NM, "WirelessEnabled").await else {
        return json!({ "topic": "network", "available": false, "wifiEnabled": false, "type": "", "name": "" });
    };
    let wifi_on = bool::try_from(wifi).unwrap_or(false);
    let active: Vec<OwnedObjectPath> = match get(conn, NM, NM_PATH, NM, "ActiveConnections").await {
        Ok(v) => Vec::<OwnedObjectPath>::try_from(v).unwrap_or_default(),
        Err(_) => Vec::new(),
    };
    let (mut kind, mut name) = ("", String::new());
    for ac in active {
        let iface = "org.freedesktop.NetworkManager.Connection.Active";
        let Ok(t) = get(conn, NM, ac.as_str(), iface, "Type").await else { continue };
        let t = String::try_from(t).unwrap_or_default();
        let id = match get(conn, NM, ac.as_str(), iface, "Id").await { Ok(v) => String::try_from(v).unwrap_or_default(), Err(_) => String::new() };
        if t == "802-3-ethernet" { kind = "ethernet"; name = id }
        else if t == "802-11-wireless" && kind != "ethernet" { kind = "wifi"; name = id }
    }
    json!({ "topic": "network", "available": true, "wifiEnabled": wifi_on, "type": kind, "name": name })
}

/// The VPN connections NetworkManager knows (OpenVPN, WireGuard, …), as
/// `nmcli connection show` lists them: by name, and whether one is up.
async fn vpn_state(conn: &Connection) -> Value {
    let settings = "/org/freedesktop/NetworkManager/Settings";
    let mut list = Vec::new();
    let paths: Vec<OwnedObjectPath> = match conn.call_method(Some(NM), settings, Some("org.freedesktop.NetworkManager.Settings"), "ListConnections", &()).await {
        Ok(m) => m.body().deserialize().unwrap_or_default(),
        Err(_) => return json!({ "topic": "vpn", "list": [] }),
    };
    let mut up = Vec::new();
    if let Ok(v) = get(conn, NM, NM_PATH, NM, "ActiveConnections").await {
        for ac in Vec::<OwnedObjectPath>::try_from(v).unwrap_or_default() {
            if let Ok(u) = get(conn, NM, ac.as_str(), "org.freedesktop.NetworkManager.Connection.Active", "Uuid").await {
                up.push(String::try_from(u).unwrap_or_default());
            }
        }
    }
    for p in paths {
        let Ok(m) = conn.call_method(Some(NM), p.as_str(), Some("org.freedesktop.NetworkManager.Settings.Connection"), "GetSettings", &()).await else { continue };
        let Ok(cfg) = m.body().deserialize::<HashMap<String, HashMap<String, OwnedValue>>>() else { continue };
        let Some(c) = cfg.get("connection") else { continue };
        let text = |k: &str| c.get(k).and_then(|v| String::try_from(v.try_clone().ok()?).ok()).unwrap_or_default();
        let kind = text("type");
        if kind != "vpn" && kind != "wireguard" { continue; }
        list.push(json!({ "name": text("id"), "active": up.contains(&text("uuid")) }));
    }
    json!({ "topic": "vpn", "list": list })
}

/// Drives and partitions with a file system, from UDisks2, as `lsblk` gave
/// them to the shell: [{dev, label, size, mount, rm}]. `rm`: removable or on
/// USB; swap, encrypted containers, loop and mapped devices are left out.
pub async fn drives() -> Value {
    let Ok(conn) = Connection::system().await else { return Value::Null };
    let Ok(m) = conn.call_method(Some("org.freedesktop.UDisks2"), "/org/freedesktop/UDisks2", Some("org.freedesktop.DBus.ObjectManager"), "GetManagedObjects", &()).await else { return Value::Null };
    type Objects = HashMap<OwnedObjectPath, HashMap<String, HashMap<String, OwnedValue>>>;
    let Ok(objects) = m.body().deserialize::<Objects>() else { return Value::Null };
    let prop = |o: &HashMap<String, HashMap<String, OwnedValue>>, iface: &str, k: &str| -> Option<OwnedValue> {
        o.get(&format!("org.freedesktop.UDisks2.{iface}"))?.get(k)?.try_clone().ok()
    };
    let text = |v: Option<OwnedValue>| v.and_then(|v| String::try_from(v).ok()).unwrap_or_default();
    let flag = |v: Option<OwnedValue>| v.and_then(|v| bool::try_from(v).ok()).unwrap_or(false);
    let bytes = |v: Option<OwnedValue>| -> String {
        let b: Vec<u8> = v.and_then(|v| Vec::<u8>::try_from(v).ok()).unwrap_or_default();
        String::from_utf8_lossy(b.split(|c| *c == 0).next().unwrap_or(&[])).into_owned()
    };
    let mut out = Vec::new();
    for (_, o) in objects.iter() {
        if !o.contains_key("org.freedesktop.UDisks2.Block") || o.contains_key("org.freedesktop.UDisks2.Loop") { continue; }
        let backing = prop(o, "Block", "CryptoBackingDevice").and_then(|v| OwnedObjectPath::try_from(v).ok());
        if backing.as_ref().map(|b| b.as_str() != "/").unwrap_or(false) { continue; }
        // Partitions, and whole disks with a file system; not mapped (LVM,
        // RAID) or memory devices. Some NVMe disks have no drive object.
        let drive = prop(o, "Block", "Drive").and_then(|v| OwnedObjectPath::try_from(v).ok()).filter(|d| d.as_str() != "/");
        if drive.is_none() && !o.contains_key("org.freedesktop.UDisks2.Partition") { continue; }
        let fstype = text(prop(o, "Block", "IdType"));
        if fstype.is_empty() || fstype == "swap" || fstype == "crypto_LUKS" { continue; }
        let d = drive.as_ref().and_then(|d| objects.get(d));
        let rm = d.map(|d| flag(prop(d, "Drive", "Removable")) || flag(prop(d, "Drive", "MediaRemovable"))
            || text(prop(d, "Drive", "ConnectionBus")) == "usb").unwrap_or(false);
        let mount = prop(o, "Filesystem", "MountPoints")
            .and_then(|v| Vec::<Vec<u8>>::try_from(v).ok())
            .and_then(|m| m.into_iter().next())
            .map(|b| String::from_utf8_lossy(b.split(|c| *c == 0).next().unwrap_or(&[])).into_owned())
            .unwrap_or_default();
        out.push(json!({ "dev": bytes(prop(o, "Block", "Device")), "label": text(prop(o, "Block", "IdLabel")),
            "size": prop(o, "Block", "Size").and_then(|v| u64::try_from(v).ok()).unwrap_or(0), "mount": mount, "rm": rm }));
    }
    out.sort_by(|a, b| a["dev"].as_str().cmp(&b["dev"].as_str()));
    Value::Array(out)
}

fn signals(sender: &str, iface: &str, member: Option<&str>, path: Option<&str>) -> zbus::Result<MatchRule<'static>> {
    let mut b = MatchRule::builder().msg_type(zbus::message::Type::Signal)
        .sender(sender.to_owned())?.interface(iface.to_owned())?;
    if let Some(m) = member { b = b.member(m.to_owned())?; }
    if let Some(p) = path { b = b.path(p.to_owned())?; }
    Ok(b.build())
}

async fn bus(hub: &Arc<Hub>) -> zbus::Result<()> {
    let conn = Connection::system().await?;

    // Network: NetworkManager's own changes, and it starting or stopping.
    let nm_props = MessageStream::for_match_rule(
        signals(NM, "org.freedesktop.DBus.Properties", Some("PropertiesChanged"), Some(NM_PATH))?, &conn, Some(64)).await?;
    let nm_owner = MessageStream::for_match_rule(
        MatchRule::builder().msg_type(zbus::message::Type::Signal).sender("org.freedesktop.DBus")?
            .interface("org.freedesktop.DBus")?.member("NameOwnerChanged")?.add_arg(NM)?.build(), &conn, Some(16)).await?;
    // Drives: UDisks2 adds or removes a block device or drive.
    let mut drives = MessageStream::for_match_rule(
        signals("org.freedesktop.UDisks2", "org.freedesktop.DBus.ObjectManager", None, None)?, &conn, Some(64)).await?;
    // The session: about to sleep, or asked to lock (loginctl lock-session).
    let mut sleep = MessageStream::for_match_rule(
        signals("org.freedesktop.login1", "org.freedesktop.login1.Manager", Some("PrepareForSleep"), None)?, &conn, Some(16)).await?;
    let mut lock = MessageStream::for_match_rule(
        signals("org.freedesktop.login1", "org.freedesktop.login1.Session", Some("Lock"), None)?, &conn, Some(16)).await?;

    // VPN: connections added, removed or renamed.
    let nm_settings = MessageStream::for_match_rule(
        signals(NM, "org.freedesktop.NetworkManager.Settings", None, None)?, &conn, Some(16)).await?;
    let nm_updated = MessageStream::for_match_rule(
        signals(NM, "org.freedesktop.NetworkManager.Settings.Connection", Some("Updated"), None)?, &conn, Some(16)).await?;
    let mut net_changes = futures_util::stream::select(
        futures_util::stream::select(nm_props, nm_owner), futures_util::stream::select(nm_settings, nm_updated));
    let publish = |v: serde_json::Value| {
        let l = line(&v);
        let changed = hub.network.send_if_modified(|cur| if *cur != l { *cur = l.clone(); true } else { false });
        if changed { let _ = hub.events.send(l); }
    };
    publish(network_state(&conn).await);
    hub.retain("vpn", vpn_state(&conn).await);

    loop {
        tokio::select! {
            m = net_changes.next() => {
                if m.is_none() { return Ok(()) }
                // Changes come in bursts: wait a moment, then look once.
                tokio::time::sleep(Duration::from_millis(300)).await;
                while let Some(Some(_)) = net_changes.next().now_or_never() {}
                publish(network_state(&conn).await);
                hub.retain("vpn", vpn_state(&conn).await);
            }
            m = drives.next() => match m {
                Some(Ok(msg)) => if matches!(msg.header().member().map(|m| m.as_str()), Some("InterfacesAdded" | "InterfacesRemoved")) {
                    hub.send(json!({ "topic": "drives" }));
                },
                Some(Err(_)) => {}
                None => return Ok(()),
            },
            m = sleep.next() => match m {
                Some(Ok(msg)) => if msg.body().deserialize::<bool>().unwrap_or(false) {
                    hub.send(json!({ "topic": "login", "event": "sleep" }));
                },
                Some(Err(_)) => {}
                None => return Ok(()),
            },
            m = lock.next() => match m {
                Some(Ok(_)) => hub.send(json!({ "topic": "login", "event": "lock" })),
                Some(Err(_)) => {}
                None => return Ok(()),
            },
        }
    }
}

/// The system bus parts; if the bus goes away, try again a little later.
pub async fn system_bus(hub: Arc<Hub>) {
    loop {
        if let Err(e) = bus(&hub).await { eprintln!("voidlined: system bus: {e}"); }
        tokio::time::sleep(Duration::from_secs(10)).await;
    }
}
