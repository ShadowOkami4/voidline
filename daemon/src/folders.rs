//! Folder watching (inotify) for the scans: a game installed or removed, new
//! grid art, a Wallpaper Engine background downloaded. The shell hears
//! {"topic":"changed","what":"steam|grid|engine"} a few seconds after the
//! last change (Steam rewrites its files often while it downloads) and asks
//! again. A folder is watched once a scan has found it.

use std::collections::HashMap;
use std::ffi::CString;
use std::os::unix::ffi::OsStrExt;
use std::os::unix::io::{FromRawFd, OwnedFd, RawFd};
use std::sync::Arc;
use std::time::Duration;

use serde_json::json;
use tokio::io::unix::AsyncFd;

use crate::scan::Watch;
use crate::Hub;

#[derive(Default)]
pub struct Watcher {
    fd: Option<RawFd>,
    wds: HashMap<i32, &'static str>,
}

impl Watcher {
    pub fn add(&mut self, list: &Watch) {
        let Some(fd) = self.fd else { return };
        let mask = libc::IN_CREATE | libc::IN_DELETE | libc::IN_MOVED_FROM | libc::IN_MOVED_TO
            | libc::IN_CLOSE_WRITE | libc::IN_ONLYDIR;
        for (path, what) in list {
            let Ok(c) = CString::new(path.as_os_str().as_bytes()) else { continue };
            // The same folder twice gives the same number.
            let wd = unsafe { libc::inotify_add_watch(fd, c.as_ptr(), mask) };
            if wd >= 0 { self.wds.insert(wd, what); }
        }
    }
}

pub async fn run(hub: Arc<Hub>) {
    let fd = unsafe { libc::inotify_init1(libc::IN_NONBLOCK | libc::IN_CLOEXEC) };
    if fd < 0 { return; }
    // Safe: the descriptor is ours alone and stays open while `afd` lives.
    let owned = unsafe { OwnedFd::from_raw_fd(fd) };
    let afd = match unsafe { AsyncFd::register(owned) } {
        Ok(a) => a,
        Err(_) => { eprintln!("voidlined: folder watching unavailable"); return }
    };
    hub.watcher.lock().unwrap().fd = Some(fd);
    let mut buf = vec![0u8; 16 * 1024];
    let mut pending: Vec<&'static str> = Vec::new();
    loop {
        let quiet = tokio::time::sleep(Duration::from_secs(3));
        tokio::select! {
            ready = afd.readable() => {
                let Ok(mut g) = ready else { return };
                let n = unsafe { libc::read(fd, buf.as_mut_ptr().cast(), buf.len()) };
                if n <= 0 { g.clear_ready(); continue; }
                let mut i = 0usize;
                let mut w = hub.watcher.lock().unwrap();
                while i + 16 <= n as usize {
                    let wd = i32::from_ne_bytes(buf[i..i + 4].try_into().unwrap());
                    let mask = u32::from_ne_bytes(buf[i + 4..i + 8].try_into().unwrap());
                    let len = u32::from_ne_bytes(buf[i + 12..i + 16].try_into().unwrap()) as usize;
                    let name = &buf[i + 16..(i + 16 + len).min(n as usize)];
                    let name = &name[..name.iter().position(|&b| b == 0).unwrap_or(name.len())];
                    i += 16 + len;
                    if mask & libc::IN_IGNORED != 0 { w.wds.remove(&wd); continue; }
                    let Some(&what) = w.wds.get(&wd) else { continue };
                    // Only the app manifests matter in a library folder.
                    if what == "steam" && !name.starts_with(b"appmanifest_") { continue; }
                    if !pending.contains(&what) { pending.push(what); }
                }
            }
            _ = quiet, if !pending.is_empty() => {
                for what in pending.drain(..) { hub.send(json!({ "topic": "changed", "what": what })); }
            }
        }
    }
}
