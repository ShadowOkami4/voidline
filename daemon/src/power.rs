//! What a computer on mains power draws and how warm it runs, for the
//! Power & lock page of a desktop: the processor's temperature (hwmon) and
//! the graphics card's draw, limit, heat and load. NVIDIA cards are read
//! through NVML (libnvidia-ml, loaded only while someone asks, never through
//! nvidia-smi), AMD cards through their hwmon files. Read only while some
//! client asks, as often as the fastest asks:
//!   {"topic":"power","ct":°C,"gpu":{"name":…,"w":W,"cap":W,"t":°C,"load":%}|null}

use std::ffi::{c_char, c_int, c_uint, c_void, CStr};
use std::path::{Path, PathBuf};
use std::sync::Arc;
use std::time::Duration;

use serde_json::{json, Value};

use crate::Hub;

fn read(p: &Path) -> Option<String> {
    std::fs::read_to_string(p).ok().map(|s| s.trim().to_string())
}
fn num(p: &Path) -> Option<f64> {
    read(p)?.parse().ok()
}

/// hwmon folders with their names.
fn hwmons() -> Vec<(String, PathBuf)> {
    let Ok(dir) = std::fs::read_dir("/sys/class/hwmon") else { return Vec::new() };
    dir.flatten().filter_map(|e| Some((read(&e.path().join("name"))?, e.path()))).collect()
}

/// The processor package temperature: coretemp "Package id 0", k10temp or
/// zenpower "Tctl"/"Tdie", else their first sensor. 0 when there is none.
fn cpu_heat(mons: &[(String, PathBuf)]) -> i64 {
    for (name, dir) in mons {
        if !matches!(name.as_str(), "coretemp" | "k10temp" | "zenpower") { continue }
        let mut first = None;
        for n in 1..=16 {
            let Some(t) = num(&dir.join(format!("temp{n}_input"))) else { continue };
            let label = read(&dir.join(format!("temp{n}_label"))).unwrap_or_default();
            if label.starts_with("Package") || label == "Tctl" || label == "Tdie" { return (t / 1000.0).round() as i64 }
            first.get_or_insert(t);
        }
        if let Some(t) = first { return (t / 1000.0).round() as i64 }
    }
    0
}

/// An AMD card through hwmon (power in µW, heat in m°C).
fn amd(mons: &[(String, PathBuf)]) -> Option<Value> {
    let (_, dir) = mons.iter().find(|(n, _)| n == "amdgpu")?;
    let w = num(&dir.join("power1_average")).or_else(|| num(&dir.join("power1_input")))? / 1e6;
    let cap = num(&dir.join("power1_cap")).map(|v| v / 1e6).unwrap_or(0.0);
    let t = num(&dir.join("temp1_input")).map(|v| v / 1000.0).unwrap_or(0.0);
    let load = num(&dir.join("device/gpu_busy_percent")).unwrap_or(0.0);
    Some(json!({ "name": "AMD Radeon", "w": (w * 10.0).round() / 10.0, "cap": cap.round(), "t": t.round(), "load": load }))
}

// ---- NVML ----------------------------------------------------------------------------

type Fn0 = unsafe extern "C" fn() -> c_int;
type FnHandle = unsafe extern "C" fn(c_uint, *mut *mut c_void) -> c_int;
type FnName = unsafe extern "C" fn(*mut c_void, *mut c_char, c_uint) -> c_int;
type FnUint = unsafe extern "C" fn(*mut c_void, *mut c_uint) -> c_int;
type FnTemp = unsafe extern "C" fn(*mut c_void, c_int, *mut c_uint) -> c_int;
#[repr(C)]
struct Utilization { gpu: c_uint, memory: c_uint }
type FnUtil = unsafe extern "C" fn(*mut c_void, *mut Utilization) -> c_int;

/// libnvidia-ml, opened and initialised, with the first card.
pub struct Nvml {
    lib: *mut c_void,
    dev: *mut c_void,
    name: String,
    shutdown: Fn0,
    power: FnUint,
    limit: FnUint,
    temp: FnTemp,
    util: FnUtil,
}
// Only ever used by one blocking task at a time.
unsafe impl Send for Nvml {}

impl Nvml {
    pub fn open() -> Option<Nvml> {
        unsafe {
            let lib = libc::dlopen(c"libnvidia-ml.so.1".as_ptr(), libc::RTLD_NOW | libc::RTLD_LOCAL);
            if lib.is_null() { return None }
            let sym = |n: &CStr| { let p = libc::dlsym(lib, n.as_ptr()); (!p.is_null()).then_some(p) };
            let found = (|| Some((
                std::mem::transmute::<*mut c_void, Fn0>(sym(c"nvmlInit_v2")?),
                std::mem::transmute::<*mut c_void, Fn0>(sym(c"nvmlShutdown")?),
                std::mem::transmute::<*mut c_void, FnHandle>(sym(c"nvmlDeviceGetHandleByIndex_v2")?),
                std::mem::transmute::<*mut c_void, FnName>(sym(c"nvmlDeviceGetName")?),
                std::mem::transmute::<*mut c_void, FnUint>(sym(c"nvmlDeviceGetPowerUsage")?),
                std::mem::transmute::<*mut c_void, FnUint>(sym(c"nvmlDeviceGetEnforcedPowerLimit")?),
                std::mem::transmute::<*mut c_void, FnTemp>(sym(c"nvmlDeviceGetTemperature")?),
                std::mem::transmute::<*mut c_void, FnUtil>(sym(c"nvmlDeviceGetUtilizationRates")?),
            )))();
            let Some((init, shutdown, handle, name_of, power, limit, temp, util)) = found else { libc::dlclose(lib); return None };
            if init() != 0 { libc::dlclose(lib); return None }
            let mut dev = std::ptr::null_mut();
            if handle(0, &mut dev) != 0 { shutdown(); libc::dlclose(lib); return None }
            let mut buf = [0 as c_char; 96];
            let name = if name_of(dev, buf.as_mut_ptr(), buf.len() as c_uint) == 0 {
                CStr::from_ptr(buf.as_ptr()).to_string_lossy().into_owned()
            } else { String::from("NVIDIA") };
            Some(Nvml { lib, dev, name, shutdown, power, limit, temp, util })
        }
    }
    fn reading(&self) -> Value {
        unsafe {
            let (mut mw, mut cap, mut t) = (0, 0, 0);
            let mut u = Utilization { gpu: 0, memory: 0 };
            let w = if (self.power)(self.dev, &mut mw) == 0 { json!((mw as f64 / 100.0).round() / 10.0) } else { Value::Null };
            if (self.limit)(self.dev, &mut cap) != 0 { cap = 0 }
            if (self.temp)(self.dev, 0, &mut t) != 0 { t = 0 }
            if (self.util)(self.dev, &mut u) != 0 { u.gpu = 0 }
            json!({ "name": self.name, "w": w, "cap": (cap as f64 / 1000.0).round(), "t": t, "load": u.gpu })
        }
    }
}
impl Drop for Nvml {
    fn drop(&mut self) {
        unsafe { (self.shutdown)(); libc::dlclose(self.lib); }
    }
}

/// One reading; NVML stays open between readings (`nvml`, tried once).
fn once(nvml: &mut Option<Option<Nvml>>) -> Value {
    let mons = hwmons();
    let gpu = nvml.get_or_insert_with(Nvml::open).as_ref().map(Nvml::reading).or_else(|| amd(&mons));
    json!({ "topic": "power", "ct": cpu_heat(&mons), "gpu": gpu })
}

pub async fn run(hub: Arc<Hub>) {
    let mut rate = hub.power.fastest.subscribe();
    // None: not tried yet; Some(None): there is no NVIDIA card.
    let mut nvml: Option<Option<Nvml>> = None;
    loop {
        let ms = *rate.borrow_and_update();
        if ms == 0 {
            nvml = None;   // closes NVML until asked again
            if rate.changed().await.is_err() { return }
            continue;
        }
        let mut held = nvml.take();
        let (v, back) = tokio::task::spawn_blocking(move || (once(&mut held), held)).await
            .unwrap_or((Value::Null, None));
        nvml = back;
        if !v.is_null() { hub.send(v) }
        tokio::select! {
            _ = tokio::time::sleep(Duration::from_millis(ms)) => {}
            r = rate.changed() => if r.is_err() { return },
        }
    }
}
