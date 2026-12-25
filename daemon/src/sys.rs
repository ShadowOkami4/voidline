//! System load: processor, memory, heat and uptime from /proc and /sys,
//! read while some client asks, as often as the fastest asks.

use std::sync::Arc;
use std::time::Duration;

use serde_json::json;

use crate::Hub;

fn numbers(path: &str) -> Option<Vec<u64>> {
    let s = std::fs::read_to_string(path).ok()?;
    let first = s.lines().next()?;
    Some(first.split_whitespace().skip(1).filter_map(|x| x.parse().ok()).collect())
}

fn memory() -> (u64, u64) {
    let (mut total, mut avail) = (0, 0);
    if let Ok(s) = std::fs::read_to_string("/proc/meminfo") {
        for l in s.lines() {
            let mut it = l.split_whitespace();
            match it.next() {
                Some("MemTotal:") => total = it.next().and_then(|v| v.parse().ok()).unwrap_or(0),
                Some("MemAvailable:") => { avail = it.next().and_then(|v| v.parse().ok()).unwrap_or(0); break }
                _ => {}
            }
        }
    }
    (total, avail)
}

/// The hottest thermal zone, in degrees (0 when none can be read).
fn heat() -> i64 {
    let Ok(dir) = std::fs::read_dir("/sys/class/thermal") else { return 0 };
    dir.flatten()
        .filter(|e| e.file_name().to_string_lossy().starts_with("thermal_zone"))
        .filter_map(|e| std::fs::read_to_string(e.path().join("temp")).ok())
        .filter_map(|t| t.trim().parse::<i64>().ok())
        .max().unwrap_or(0).max(0) / 1000
}

fn uptime() -> u64 {
    std::fs::read_to_string("/proc/uptime").ok()
        .and_then(|s| s.split_whitespace().next().and_then(|v| v.parse::<f64>().ok()))
        .map(|v| v as u64).unwrap_or(0)
}

pub async fn run(hub: Arc<Hub>) {
    let mut rate = hub.sys.fastest.subscribe();
    let mut prev: Option<(u64, u64)> = None;
    loop {
        let ms = *rate.borrow_and_update();
        if ms == 0 {
            prev = None;
            if rate.changed().await.is_err() { return }
            continue;
        }
        let mut cpu = None;
        if let Some(n) = numbers("/proc/stat") {
            let idle = n.get(3).copied().unwrap_or(0) + n.get(4).copied().unwrap_or(0);
            let total: u64 = n.iter().sum();
            if let Some((pi, pt)) = prev {
                if total > pt { cpu = Some(1.0 - (idle.saturating_sub(pi)) as f64 / (total - pt) as f64) }
            }
            prev = Some((idle, total));
        }
        let (mt, ma) = memory();
        hub.send(json!({ "topic": "sys", "cpu": cpu, "mt": mt, "ma": ma, "t": heat(), "up": uptime() }));
        tokio::select! {
            _ = tokio::time::sleep(Duration::from_millis(ms)) => {}
            r = rate.changed() => if r.is_err() { return },
        }
    }
}
