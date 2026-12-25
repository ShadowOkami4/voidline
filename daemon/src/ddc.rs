//! Brightness of monitors on a cable, over the cable itself (DDC/CI on the
//! graphics card's I2C buses), as ddcutil does it but without starting a
//! program for every step of a slider.
//!
//! {"req":"displays"} answers [{bus, mfg, model, serial, max, now}] for every
//! monitor that answers; the shell matches them to its screens by model and
//! serial. {"ddc":{"bus":7,"value":40}} sets one; while a slider moves only
//! the newest value per monitor is sent. Access to /dev/i2c-* comes from
//! ddcutil's udev rule (the logged-in user) or the i2c group.

use std::collections::HashMap;
use std::fs::{self, File, OpenOptions};
use std::io::{Read, Write};
use std::os::unix::io::AsRawFd;
use std::path::Path;
use std::sync::Mutex;
use std::thread::sleep;
use std::time::Duration;

use serde_json::{json, Value};

const I2C_SLAVE: libc::c_ulong = 0x0703;
const DDC: u16 = 0x37;
const EDID: u16 = 0x50;
const BRIGHTNESS: u8 = 0x10;

fn open(bus: u32, addr: u16) -> std::io::Result<File> {
    let f = OpenOptions::new().read(true).write(true).open(format!("/dev/i2c-{bus}"))?;
    if unsafe { libc::ioctl(f.as_raw_fd(), I2C_SLAVE as _, addr as libc::c_ulong) } < 0 {
        return Err(std::io::Error::last_os_error());
    }
    Ok(f)
}

/// Buses on a graphics card (PCI class 0x03), as ddcutil's udev rule picks them.
fn display_buses() -> Vec<u32> {
    let mut out = Vec::new();
    for e in fs::read_dir("/sys/bus/i2c/devices").into_iter().flatten().flatten() {
        let name = e.file_name().to_string_lossy().into_owned();
        let Some(n) = name.strip_prefix("i2c-").and_then(|n| n.parse::<u32>().ok()) else { continue };
        let Ok(mut p) = fs::canonicalize(e.path()) else { continue };
        let mut gpu = false;
        while p.pop() {
            if let Ok(c) = fs::read_to_string(p.join("class")) { if c.trim().starts_with("0x03") { gpu = true; break; } }
            if p == Path::new("/sys/devices") { break; }
        }
        if gpu && Path::new(&format!("/dev/i2c-{n}")).exists() { out.push(n); }
    }
    out.sort();
    out
}

/// Maker (three letters), model name and serial from the monitor's EDID.
fn edid(bus: u32) -> Option<(String, String, String)> {
    let mut f = open(bus, EDID).ok()?;
    f.write_all(&[0]).ok()?;
    let mut e = [0u8; 128];
    f.read_exact(&mut e).ok()?;
    if e[..8] != [0, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0] { return None; }
    let id = u16::from_be_bytes([e[8], e[9]]);
    let mfg: String = [(id >> 10) & 31, (id >> 5) & 31, id & 31].iter().map(|c| (b'@' + *c as u8) as char).collect();
    let (mut model, mut serial) = (String::new(), String::new());
    for d in [54usize, 72, 90, 108] {
        if e[d] != 0 || e[d + 1] != 0 || e[d + 2] != 0 { continue; }
        let text: String = e[d + 5..d + 18].iter().take_while(|&&b| b != 0x0A)
            .filter(|b| b.is_ascii_graphic() || **b == b' ').map(|&b| b as char).collect::<String>().trim().to_string();
        match e[d + 3] { 0xFC => model = text, 0xFF => serial = text, _ => {} }
    }
    Some((mfg, model, serial))
}

fn checksum(first: u8, bytes: &[u8]) -> u8 { bytes.iter().fold(first, |a, b| a ^ b) }

/// The brightness now and its most, or None if the monitor does not answer.
fn get(bus: u32) -> Option<(u16, u16)> {
    let mut f = open(bus, DDC).ok()?;
    for _ in 0..3 {
        let mut msg = vec![0x51, 0x82, 0x01, BRIGHTNESS];
        msg.push(checksum(0x6E, &msg));
        if f.write_all(&msg).is_err() { sleep(Duration::from_millis(50)); continue; }
        sleep(Duration::from_millis(45));
        let mut r = [0u8; 11];
        if f.read_exact(&mut r).is_err() { sleep(Duration::from_millis(50)); continue; }
        // 6E 88 02 <result> 10 <type> <max> <now> <checksum>
        if r[1] != 0x88 || r[2] != 0x02 || r[3] != 0 || r[4] != BRIGHTNESS || checksum(0x50, &r[..10]) != r[10] {
            sleep(Duration::from_millis(50));
            continue;
        }
        return Some((u16::from_be_bytes([r[8], r[9]]), u16::from_be_bytes([r[6], r[7]])));
    }
    None
}

fn set(bus: u32, value: u16) -> bool {
    let Ok(mut f) = open(bus, DDC) else { return false };
    let [hi, lo] = value.to_be_bytes();
    let mut msg = vec![0x51, 0x84, 0x03, BRIGHTNESS, hi, lo];
    msg.push(checksum(0x6E, &msg));
    let ok = f.write_all(&msg).is_ok();
    // Monitors need a moment before the next command.
    sleep(Duration::from_millis(50));
    ok
}

pub fn displays() -> Value {
    let mut out = Vec::new();
    for bus in display_buses() {
        let Some((mfg, model, serial)) = edid(bus) else { continue };
        let Some((now, max)) = get(bus) else { continue };
        out.push(json!({ "bus": bus, "mfg": mfg, "model": model, "serial": serial, "max": max, "now": now }));
    }
    Value::Array(out)
}

/// Values still to send, per bus; a bus with an entry has a sender running.
static WAITING: Mutex<Option<HashMap<u32, Option<u16>>>> = Mutex::new(None);

/// Sets a monitor's brightness soon; a newer value replaces one not sent yet.
pub fn set_soon(bus: u32, value: u16) {
    if !display_buses().contains(&bus) { return; }
    let mut w = WAITING.lock().unwrap();
    let map = w.get_or_insert_with(HashMap::new);
    let running = map.contains_key(&bus);
    map.insert(bus, Some(value));
    if running { return; }
    std::thread::spawn(move || loop {
        let next = {
            let mut w = WAITING.lock().unwrap();
            let map = w.get_or_insert_with(HashMap::new);
            match map.get_mut(&bus).and_then(Option::take) {
                Some(v) => v,
                None => { map.remove(&bus); return }
            }
        };
        set(bus, next);
    });
}
