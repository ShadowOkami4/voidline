//! The Bluetooth pairing agent (org.bluez.Agent1), instead of
//! `bluetoothctl --agent`. Registered as the default agent while a client
//! wants it ({"bt":true}); its questions go to the clients, the first answer
//! ({"btAnswer":"yes|no|<code>"}) goes back to BlueZ. One service, one
//! agent: a second shell no longer takes the role from the first.
//!
//!   {"topic":"bt","ready":true|false}                     the agent is (not) registered
//!   {"topic":"bt","ask":{"kind":…,"code":…,"device":…}}   confirm, show, pin, passkey, accept, service
//!   {"topic":"bt","cancel":true}                          BlueZ took the question back

use std::sync::Arc;
use std::time::Duration;

use futures_util::StreamExt;
use serde_json::json;
use tokio::sync::oneshot;
use zbus::zvariant::{ObjectPath, OwnedObjectPath};
use zbus::{interface, Connection, MatchRule, MessageStream};

use crate::Hub;

const PATH: &str = "/org/voidline/agent";

#[derive(Debug, zbus::DBusError)]
#[zbus(prefix = "org.bluez.Error")]
pub enum BtError {
    #[zbus(error)]
    ZBus(zbus::Error),
    Rejected(String),
    Canceled(String),
}

struct Agent { hub: Arc<Hub> }

impl Agent {
    async fn ask(&self, kind: &str, code: String, device: &OwnedObjectPath) -> Result<String, BtError> {
        let (tx, rx) = oneshot::channel();
        // A newer question replaces an older one; BlueZ asks one at a time.
        *self.hub.bt_answer.lock().unwrap() = Some(tx);
        self.hub.send(json!({ "topic": "bt", "ask": { "kind": kind, "code": code, "device": device.as_str() } }));
        match tokio::time::timeout(Duration::from_secs(90), rx).await {
            Ok(Ok(a)) => Ok(a),
            _ => {
                self.hub.send(json!({ "topic": "bt", "cancel": true }));
                Err(BtError::Canceled("no answer".into()))
            }
        }
    }
    async fn yes(&self, kind: &str, code: String, device: &OwnedObjectPath) -> Result<(), BtError> {
        match self.ask(kind, code, device).await?.as_str() {
            "yes" => Ok(()),
            _ => Err(BtError::Rejected("refused".into())),
        }
    }
    fn show(&self, code: String, device: &OwnedObjectPath) {
        self.hub.send(json!({ "topic": "bt", "ask": { "kind": "show", "code": code, "device": device.as_str() } }));
    }
}

#[interface(name = "org.bluez.Agent1")]
impl Agent {
    async fn release(&self) {}
    async fn request_pin_code(&self, device: OwnedObjectPath) -> Result<String, BtError> {
        let a = self.ask("pin", String::new(), &device).await?;
        if a.is_empty() || a == "no" { Err(BtError::Rejected("refused".into())) } else { Ok(a) }
    }
    async fn display_pin_code(&self, device: OwnedObjectPath, pincode: String) { self.show(pincode, &device) }
    async fn request_passkey(&self, device: OwnedObjectPath) -> Result<u32, BtError> {
        self.ask("passkey", String::new(), &device).await?.trim().parse::<u32>()
            .ok().filter(|v| *v <= 999_999).ok_or_else(|| BtError::Rejected("refused".into()))
    }
    async fn display_passkey(&self, device: OwnedObjectPath, passkey: u32, _entered: u16) { self.show(format!("{passkey:06}"), &device) }
    async fn request_confirmation(&self, device: OwnedObjectPath, passkey: u32) -> Result<(), BtError> {
        self.yes("confirm", format!("{passkey:06}"), &device).await
    }
    async fn request_authorization(&self, device: OwnedObjectPath) -> Result<(), BtError> {
        self.yes("accept", String::new(), &device).await
    }
    async fn authorize_service(&self, device: OwnedObjectPath, _uuid: String) -> Result<(), BtError> {
        self.yes("service", String::new(), &device).await
    }
    async fn cancel(&self) {
        self.hub.bt_answer.lock().unwrap().take();
        self.hub.send(json!({ "topic": "bt", "cancel": true }));
    }
}

/// The bus the agent lives on: the system bus, or for tests the session bus
/// (VOIDLINED_BT_BUS=session, nothing registered with BlueZ then).
async fn bus() -> zbus::Result<(Connection, bool)> {
    if std::env::var("VOIDLINED_BT_BUS").as_deref() == Ok("session") {
        let c = Connection::session().await?;
        return Ok((c, false));
    }
    Ok((Connection::system().await?, true))
}

async fn register(conn: &Connection) -> zbus::Result<()> {
    let path = ObjectPath::try_from(PATH)?;
    conn.call_method(Some("org.bluez"), "/org/bluez", Some("org.bluez.AgentManager1"), "RegisterAgent", &(&path, "KeyboardDisplay")).await?;
    conn.call_method(Some("org.bluez"), "/org/bluez", Some("org.bluez.AgentManager1"), "RequestDefaultAgent", &(&path,)).await?;
    Ok(())
}

pub async fn run(hub: Arc<Hub>) {
    let mut want = hub.bt_want.subscribe();
    loop {
        // Wait until a client wants the agent.
        while !*want.borrow_and_update() {
            if want.changed().await.is_err() { return; }
        }
        let (conn, system) = match bus().await {
            Ok(c) => c,
            Err(e) => {
                eprintln!("voidlined: bluetooth agent: {e}");
                tokio::time::sleep(Duration::from_secs(10)).await;
                continue;
            }
        };
        if conn.object_server().at(PATH, Agent { hub: hub.clone() }).await.is_err() { return; }
        // BlueZ starting again forgets agents: register once more then.
        let owner = MatchRule::builder().msg_type(zbus::message::Type::Signal).sender("org.freedesktop.DBus").unwrap()
            .interface("org.freedesktop.DBus").unwrap().member("NameOwnerChanged").unwrap()
            .add_arg("org.bluez").unwrap().build();
        let mut owners = match MessageStream::for_match_rule(owner, &conn, Some(8)).await {
            Ok(s) => Some(s),
            Err(_) => None,
        };
        let mut retry = tokio::time::interval(Duration::from_secs(10));
        let mut ready = false;
        loop {
            if !ready {
                ready = !system || register(&conn).await.is_ok();
                hub.retain("bt", json!({ "topic": "bt", "ready": ready }));
            }
            tokio::select! {
                _ = want.changed() => if !*want.borrow_and_update() { break },
                _ = retry.tick(), if !ready => {}
                m = async { match owners.as_mut() { Some(s) => s.next().await, None => std::future::pending().await } } => {
                    if m.is_none() { break }
                    ready = false;
                    // Give BlueZ a moment to set up its manager.
                    tokio::time::sleep(Duration::from_millis(500)).await;
                }
            }
        }
        if system {
            let path = ObjectPath::try_from(PATH).unwrap();
            let _ = conn.call_method(Some("org.bluez"), "/org/bluez", Some("org.bluez.AgentManager1"), "UnregisterAgent", &(&path,)).await;
        }
        hub.bt_answer.lock().unwrap().take();
        hub.retain("bt", json!({ "topic": "bt", "ready": false }));
    }
}
