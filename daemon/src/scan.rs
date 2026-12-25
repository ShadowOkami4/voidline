//! The scans the shell asks for: the Steam library, Steam's grid art and the
//! Wallpaper Engine backgrounds. Each returns what the shell's own programs
//! (the scan in services/Games.qml, gridart.py grid, wallpaper-engine.py)
//! print, so the shell reads both the same way, and the folders worth
//! watching for changes.

use std::collections::HashSet;
use std::fs;
use std::os::unix::fs::PermissionsExt;
use std::path::{Component, Path, PathBuf};

use serde_json::{json, Map, Value};

pub type Watch = Vec<(PathBuf, &'static str)>;

fn home() -> PathBuf {
    std::env::var_os("HOME").map(PathBuf::from).unwrap_or_else(|| PathBuf::from("/"))
}

fn read_lossy(p: &Path) -> Option<String> {
    fs::read(p).ok().map(|b| String::from_utf8_lossy(&b).into_owned())
}

/// A path as Python's pathlib writes it: no doubled or trailing slashes, no ".".
fn norm(p: &Path) -> String {
    let mut out = PathBuf::new();
    for c in p.components() {
        if c != Component::CurDir { out.push(c.as_os_str()); }
    }
    out.to_string_lossy().into_owned()
}

fn sorted_dir(dir: &Path) -> Vec<PathBuf> {
    let mut v: Vec<PathBuf> = fs::read_dir(dir).map(|r| r.flatten().map(|e| e.path()).collect()).unwrap_or_default();
    v.sort();
    v
}

/// `*` as the only wildcard, as the scan's find -name patterns use it.
fn glob(pat: &str, name: &str) -> bool {
    match pat.split_once('*') {
        None => pat == name,
        Some((a, b)) => name.len() >= a.len() + b.len() && name.starts_with(a) && name.ends_with(b),
    }
}

// ---- the Steam library -------------------------------------------------------

/// The first line `"key"  "value"` of an appmanifest, as sed reads it.
fn acf_value(text: &str, key: &str) -> String {
    let quoted = format!("\"{key}\"");
    for l in text.lines() {
        let t = l.trim_start();
        let Some(rest) = t.strip_prefix(&quoted) else { continue };
        let rest = rest.trim_start();
        let Some(rest) = rest.strip_prefix('"') else { continue };
        if let Some(end) = rest.rfind('"') { return rest[..end].to_string(); }
    }
    String::new()
}

/// The first file under dir named like pat, in the order find walks.
fn find(dir: &Path, pat: &str) -> Option<PathBuf> {
    let rd = fs::read_dir(dir).ok()?;
    for e in rd.flatten() {
        if glob(pat, &e.file_name().to_string_lossy()) { return Some(e.path()); }
        if e.file_type().map(|t| t.is_dir()).unwrap_or(false) {
            if let Some(p) = find(&e.path(), pat) { return Some(p); }
        }
    }
    None
}

fn art(cache: &Path, id: &str, pats: &[&str]) -> String {
    if id.is_empty() { return String::new(); }
    let dir = cache.join(id);
    pats.iter().find_map(|p| find(&dir, p)).map(|p| p.to_string_lossy().into_owned()).unwrap_or_default()
}

/// [[id, name, size, last played, poster, hero, logo, folder], ...]
pub fn steam() -> (Value, Watch) {
    let h = home();
    let mut rows = Vec::new();
    let mut watch = Watch::new();
    for root in [h.join(".local/share/Steam"), h.join(".steam/steam"), h.join(".var/app/com.valvesoftware.Steam/data/Steam")] {
        if !root.join("steamapps").is_dir() { continue; }
        let cache = root.join("appcache/librarycache");
        let mut libs = vec![root.join("steamapps").to_string_lossy().into_owned()];
        if let Some(t) = read_lossy(&root.join("steamapps/libraryfolders.vdf")) {
            for l in t.lines() {
                let v = acf_value(l, "path");
                if !v.is_empty() { libs.push(format!("{v}/steamapps")); }
            }
        }
        libs.sort();
        libs.dedup();
        for lib in libs {
            let lib = PathBuf::from(lib);
            if lib.is_dir() { watch.push((lib.clone(), "steam")); }
            for f in sorted_dir(&lib) {
                let name = f.file_name().map(|n| n.to_string_lossy().into_owned()).unwrap_or_default();
                if !(name.starts_with("appmanifest_") && name.ends_with(".acf")) || !f.is_file() { continue; }
                let Some(t) = read_lossy(&f) else { continue };
                let id = acf_value(&t, "appid");
                let inst = acf_value(&t, "installdir");
                let dir = lib.join("common").join(&inst);
                rows.push(json!([
                    id, acf_value(&t, "name"), acf_value(&t, "SizeOnDisk"), acf_value(&t, "LastPlayed"),
                    art(&cache, &id, &["library_600x900*.jpg", "library_capsule.jpg"]),
                    art(&cache, &id, &["library_hero.jpg", "library_header.jpg", "header.jpg"]),
                    art(&cache, &id, &["logo.png"]),
                    if !inst.is_empty() && dir.is_dir() { dir.to_string_lossy().into_owned() } else { String::new() },
                ]));
            }
        }
    }
    (Value::Array(rows), watch)
}

// ---- Steam's grid folder (gridart.py grid) -----------------------------------

const ID64: u64 = 76561197960265728;

/// The userdata folder of the account Steam used last.
fn account(root: &Path) -> Option<PathBuf> {
    let users = root.join("userdata");
    let found: Vec<String> = fs::read_dir(&users).ok()?.flatten()
        .map(|e| e.file_name().to_string_lossy().into_owned())
        .filter(|n| !n.is_empty() && n.bytes().all(|b| b.is_ascii_digit())).collect();
    let mut best = String::new();
    if let Some(text) = read_lossy(&root.join("config/loginusers.vdf")) {
        // "<17 digits>" { ... } blocks; the one marked MostRecent wins.
        let b = text.as_bytes();
        let mut i = 0;
        while i + 19 <= b.len() {
            if b[i] == b'"' && b[i + 1..i + 18].iter().all(u8::is_ascii_digit) && b[i + 18] == b'"' {
                let mut j = i + 19;
                while j < b.len() && (b[j] as char).is_whitespace() { j += 1; }
                if j < b.len() && b[j] == b'{' {
                    if let Some(end) = text[j + 1..].find('}') {
                        let block = &text[j + 1..j + 1 + end];
                        let id: u64 = text[i + 1..i + 18].parse().unwrap_or(0);
                        let acc = id.saturating_sub(ID64).to_string();
                        let recent = block.split_once("\"MostRecent\"")
                            .map(|(_, r)| r.trim_start().starts_with("\"1\"")).unwrap_or(false);
                        if found.contains(&acc) && (recent || best.is_empty()) { best = acc; }
                        i = j + 1 + end + 1;
                        continue;
                    }
                }
            }
            i += 1;
        }
    }
    if best.is_empty() && found.len() == 1 { best = found[0].clone(); }
    (!best.is_empty()).then(|| users.join(best))
}

pub fn grid() -> (Value, Watch) {
    let h = home();
    let root = [h.join(".local/share/Steam"), h.join(".steam/steam"), h.join(".var/app/com.valvesoftware.Steam/data/Steam")]
        .into_iter().find(|r| r.join("userdata").is_dir())
        .map(|r| fs::canonicalize(&r).unwrap_or(r));
    let grid = root.and_then(|r| account(&r)).map(|a| a.join("config/grid"));
    let mut art = Map::new();
    let mut watch = Watch::new();
    if let Some(g) = grid.as_ref().filter(|g| g.is_dir()) {
        watch.push((g.clone(), "grid"));
        for e in fs::read_dir(g).into_iter().flatten().flatten() {
            let name = e.file_name().to_string_lossy().into_owned();
            let low = name.to_ascii_lowercase();
            let Some((stem, ext)) = low.rsplit_once('.') else { continue };
            if !matches!(ext, "png" | "jpg" | "jpeg" | "webp") { continue; }
            let digits = stem.bytes().take_while(u8::is_ascii_digit).count();
            if digits == 0 { continue; }
            let kind = match &stem[digits..] { "p" => "cover", "_hero" => "hero", "_logo" => "logo", "_icon" => "icon", _ => continue };
            let entry = art.entry(stem[..digits].to_string()).or_insert_with(|| json!({}));
            entry[kind] = json!(e.path().to_string_lossy());
        }
    }
    // What Voidline wrote there (gridart.py keeps the record).
    let state = std::env::var_os("XDG_STATE_HOME").filter(|d| !d.is_empty()).map(PathBuf::from).unwrap_or_else(|| h.join(".local/state"));
    let mut mine = Map::new();
    if let Some(Value::Object(rec)) = read_lossy(&state.join("voidline/grid-written.json")).and_then(|t| serde_json::from_str(&t).ok()) {
        for (app, kinds) in rec {
            if let Value::Object(k) = kinds {
                let mut ks: Vec<&String> = k.keys().collect();
                ks.sort();
                mine.insert(app, json!(ks));
            }
        }
    }
    let grid = grid.map(|g| g.to_string_lossy().into_owned()).unwrap_or_default();
    (json!({ "grid": grid, "art": art, "mine": mine }), watch)
}

// ---- Wallpaper Engine (wallpaper-engine.py) ----------------------------------

const WE_APP: &str = "431960";
const VIDEO: &[&str] = &[".mp4", ".webm", ".mkv", ".mov", ".avi", ".m4v"];
const IMAGE: &[&str] = &[".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp"];

/// Python's truth of a JSON value.
fn truthy(v: Option<&Value>) -> bool {
    match v {
        None | Some(Value::Null) => false,
        Some(Value::Bool(b)) => *b,
        Some(Value::Number(n)) => n.as_f64().map(|f| f != 0.0).unwrap_or(true),
        Some(Value::String(s)) => !s.is_empty(),
        Some(Value::Array(a)) => !a.is_empty(),
        Some(Value::Object(o)) => !o.is_empty(),
    }
}

/// Python's str() of a JSON value.
fn pystr(v: Option<&Value>) -> String {
    match v {
        None | Some(Value::Null) => "None".into(),
        Some(Value::Bool(b)) => if *b { "True".into() } else { "False".into() },
        Some(Value::String(s)) => s.clone(),
        Some(Value::Number(n)) => {
            if let Some(i) = n.as_i64() { i.to_string() }
            else if let Some(u) = n.as_u64() { u.to_string() }
            else {
                let f = n.as_f64().unwrap_or(0.0);
                if f.is_finite() && f.fract() == 0.0 && f.abs() < 1e16 { format!("{f:.1}") } else { format!("{f}") }
            }
        }
        Some(other) => other.to_string(),
    }
}

/// `str(v or default)`.
fn str_or(v: Option<&Value>, default: &str) -> String {
    if truthy(v) { pystr(v) } else { default.into() }
}

/// Python's float(); None when it would fail.
fn pyfloat(v: Option<&Value>, default: f64) -> Option<f64> {
    match v {
        None => Some(default),
        Some(Value::Bool(b)) => Some(if *b { 1.0 } else { 0.0 }),
        Some(Value::Number(n)) => n.as_f64(),
        Some(Value::String(s)) => s.trim().parse().ok(),
        _ => None,
    }
}

/// `<…>` tags to spaces, as re.sub(r"<[^>]*>", " ", …).
fn untag(s: &str) -> String {
    let mut out = String::with_capacity(s.len());
    let mut rest = s;
    while let Some(i) = rest.find('<') {
        out.push_str(&rest[..i]);
        match rest[i..].find('>') {
            Some(j) => { out.push(' '); rest = &rest[i + j + 1..]; }
            None => { out.push_str(&rest[i..]); rest = ""; }
        }
    }
    out.push_str(rest);
    out
}

/// Runs of white space to one space, then " -:" off both ends.
fn tidy(s: &str) -> String {
    s.split_whitespace().collect::<Vec<_>>().join(" ").trim_matches(|c| c == ' ' || c == '-' || c == ':').to_string()
}

fn capitalize(s: &str) -> String {
    let mut c = s.chars();
    match c.next() {
        Some(f) => f.to_uppercase().chain(c.flat_map(char::to_lowercase)).collect(),
        None => String::new(),
    }
}

/// The label Wallpaper Engine shows; None for the ones Voidline leaves out.
fn label_of(key: &str, text: Option<&Value>) -> Option<String> {
    let text = str_or(text, "");
    match text.as_str() {
        "ui_browse_properties_scheme_color" => return None,
        "ui_browse_properties_alignment" => return Some("Alignment".into()),
        "ui_browse_properties_scale" => return Some("Scale".into()),
        "ui_browse_properties_volume" => return Some("Volume".into()),
        "ui_browse_properties_rate" => return Some("Speed".into()),
        _ => {}
    }
    let mut t = untag(&text).replace("&nbsp;", " ");
    if let Some(r) = t.strip_prefix("ui_") {
        let r = r.strip_prefix("browse_properties_").unwrap_or(r);
        t = capitalize(&r.replace('_', " "));
    }
    let t = tidy(&t);
    Some(if t.is_empty() { key.to_string() } else { t })
}

/// A text entry that is a section title (<h1> to <h6>).
fn group_of(key: &str, p: &Map<String, Value>) -> Option<Value> {
    let text = str_or(p.get("text"), "");
    let b = text.as_bytes();
    let level = (0..b.len().saturating_sub(2)).find_map(|i| {
        let ok = b[i] == b'<' && (b[i + 1] == b'h' || b[i + 1] == b'H') && (b'1'..=b'6').contains(&b[i + 2])
            && text[i + 3..].chars().next().map(|c| !(c.is_alphanumeric() || c == '_')).unwrap_or(true);
        ok.then(|| if b[i + 2] == b'1' { 1 } else { 2 })
    })?;
    let plain = tidy(&untag(&text).replace("&nbsp;", " "));
    if plain.is_empty() || plain.starts_with("ui_") { return None; }
    Some(json!({ "key": key, "type": "group", "label": plain, "level": level,
                 "order": p.get("order").cloned().unwrap_or(json!(0)), "condition": "" }))
}

fn properties(meta: &Map<String, Value>) -> Vec<Value> {
    let mut out = Vec::new();
    let general = meta.get("general").filter(|v| truthy(Some(v)));
    let Some(Value::Object(props)) = general.and_then(|g| g.get("properties")) else { return out };
    for (key, p) in props {
        let Value::Object(p) = p else { continue };
        let ty = p.get("type").and_then(Value::as_str).unwrap_or("");
        if ty == "text" {
            if let Some(h) = group_of(key, p) { out.push(h); }
            continue;
        }
        if !matches!(ty, "bool" | "slider" | "combo" | "color" | "textinput" | "file" | "directory") || key == "schemecolor" { continue; }
        let Some(label) = label_of(key, p.get("text")) else { continue };
        let mut item = json!({ "key": key, "type": ty, "label": label, "value": p.get("value").cloned().unwrap_or(Value::Null),
                               "order": p.get("order").cloned().unwrap_or(json!(0)), "condition": str_or(p.get("condition"), "") });
        let value = p.get("value");
        match ty {
            "bool" => item["value"] = json!(match value {
                Some(Value::Bool(b)) => *b,
                Some(Value::Number(n)) => n.as_f64() == Some(1.0),
                Some(Value::String(s)) => s == "1" || s == "true",
                _ => false,
            }),
            "slider" => {
                let fallback = if truthy(p.get("fraction").or(Some(&Value::Bool(true)))) { 0.01 } else { 1.0 };
                let step = if truthy(p.get("step")) { pyfloat(p.get("step"), 0.0) } else { Some(fallback) };
                let (Some(min), Some(max), Some(step), Some(v)) =
                    (pyfloat(p.get("min"), 0.0), pyfloat(p.get("max"), 1.0), step, pyfloat(value, 0.0)) else { continue };
                item["min"] = json!(min); item["max"] = json!(max); item["step"] = json!(step); item["value"] = json!(v);
            }
            "combo" => {
                let opts: Vec<Value> = p.get("options").and_then(Value::as_array).into_iter().flatten()
                    .filter_map(|o| o.as_object()).map(|o| {
                        let v = pystr(o.get("value"));
                        json!({ "value": v, "label": label_of(&v, o.get("label")) })
                    }).collect();
                if opts.is_empty() { continue; }
                item["options"] = json!(opts);
                item["value"] = json!(pystr(value));
            }
            "color" => item["value"] = json!(str_or(value, "0 0 0")),
            _ => item["value"] = json!(str_or(value, "")),
        }
        out.push(item);
    }
    let order = |v: &Value| v["order"].as_f64().unwrap_or(0.0);
    out.sort_by(|a, b| order(a).total_cmp(&order(b)).then_with(|| a["key"].as_str().cmp(&b["key"].as_str())));
    out
}

/// Path.suffix, lower case.
fn suffix(s: &str) -> String {
    let name = s.rsplit('/').next().unwrap_or(s);
    match name.rfind('.') {
        Some(i) if i > 0 && i < name.len() - 1 => name[i..].to_lowercase(),
        _ => String::new(),
    }
}

struct Renderers { video: bool, scene: bool, assets: bool }

fn describe(folder: &Path, origin: &str, r: &Renderers) -> Value {
    let fname = folder.file_name().map(|n| n.to_string_lossy().into_owned()).unwrap_or_default();
    let mut item = json!({ "id": fname, "title": fname, "kind": "unknown", "origin": origin, "dir": norm(folder),
        "file": "", "preview": "", "state": "unsupported", "reason": "", "properties": [], "rating": "", "tags": [] });
    let meta = read_lossy(&folder.join("project.json"))
        .and_then(|t| serde_json::from_str::<Value>(t.trim_start_matches('\u{feff}')).ok());
    let Some(Value::Object(meta)) = meta else {
        item["reason"] = json!("No readable project.json (the download may be incomplete).");
        return item;
    };
    item["title"] = json!(if truthy(meta.get("title")) { pystr(meta.get("title")) } else { fname.clone() }.trim());
    item["rating"] = json!(str_or(meta.get("contentrating"), ""));
    item["tags"] = json!(meta.get("tags").and_then(Value::as_array).map(|a| a.iter().filter_map(Value::as_str).collect::<Vec<_>>()).unwrap_or_default());
    match meta.get("preview").and_then(Value::as_str).filter(|p| !p.is_empty() && folder.join(p).is_file()) {
        Some(p) => item["preview"] = json!(norm(&folder.join(p))),
        None => if let Some(p) = sorted_dir(folder).into_iter()
            .find(|p| p.file_name().map(|n| n.to_string_lossy().starts_with("preview.")).unwrap_or(false)) {
            item["preview"] = json!(norm(&p));
        },
    }
    let mut kind = str_or(meta.get("type"), "").to_lowercase();
    let file = meta.get("file").filter(|f| truthy(Some(f))).map(|f| pystr(Some(f)));
    let fsuf = file.as_deref().map(suffix).unwrap_or_default();
    if kind.is_empty() {
        if file.is_some() && VIDEO.contains(&fsuf.as_str()) { kind = "video".into(); }
        else if folder.join("scene.json").is_file() || folder.join("scene.pkg").is_file()
            || (file.is_some() && fsuf == ".json") || folder.join("materials").is_dir() { kind = "scene".into(); }
        else if truthy(meta.get("dependency")) { kind = "preset".into(); }
    }
    item["kind"] = json!(if kind.is_empty() { "unknown" } else { kind.as_str() });
    item["properties"] = json!(properties(&meta));
    let path = file.as_ref().map(|f| norm(&folder.join(f))).unwrap_or_default();
    item["file"] = json!(path);
    let (state, reason) = match kind.as_str() {
        "video" if path.is_empty() || !Path::new(&path).is_file() => ("unsupported", "The video file is missing."),
        "video" if r.video => ("ready", ""),
        "video" => ("renderer", "Needs the package qt6-multimedia to play videos."),
        "scene" | "web" if !r.scene => ("renderer", if kind == "scene" { "Scenes need rl-wallpaper-engine, which was not found." }
                                                    else { "Web wallpapers need rl-wallpaper-engine, which was not found." }),
        "scene" if !r.assets => ("renderer", "Scenes need the Wallpaper Engine app from Steam installed (its assets folder)."),
        "scene" | "web" => ("ready", ""),
        "application" => ("unsupported", "Application wallpapers are Windows programs and cannot run here."),
        "preset" => ("unsupported", "A preset for another wallpaper, not a wallpaper of its own."),
        "image" if !path.is_empty() && IMAGE.contains(&suffix(&path).as_str()) => ("ready", ""),
        _ => ("unsupported", "Unknown kind of wallpaper."),
    };
    item["state"] = json!(state);
    item["reason"] = json!(reason);
    item
}

/// Every Steam library, including ones on other drives.
fn libraries(h: &Path) -> Vec<PathBuf> {
    let data = std::env::var_os("XDG_DATA_HOME").filter(|d| !d.is_empty()).map(PathBuf::from).unwrap_or_else(|| h.join(".local/share"));
    let roots = [data.join("Steam"), h.join(".steam/steam"), h.join(".steam/root"),
                 h.join(".var/app/com.valvesoftware.Steam/.local/share/Steam"), h.join("snap/steam/common/.local/share/Steam")];
    let mut seen = HashSet::new();
    let mut out = Vec::new();
    let mut add = |p: PathBuf| {
        let key = fs::canonicalize(&p).unwrap_or_else(|_| p.clone());
        if seen.insert(key) { out.push(p); }
    };
    for root in roots {
        if !root.join("steamapps").is_dir() { continue; }
        add(root.clone());
        for name in ["steamapps/libraryfolders.vdf", "config/libraryfolders.vdf"] {
            let Some(t) = read_lossy(&root.join(name)) else { continue };
            for l in t.lines() {
                let Some(r) = l.trim_start().strip_prefix("\"path\"") else { continue };
                if !r.starts_with(char::is_whitespace) { continue; }
                let Some(r) = r.trim_start().strip_prefix('"') else { continue };
                if let Some(end) = r.find('"') { if end > 0 { add(PathBuf::from(r[..end].replace("\\\\", "\\"))); } }
            }
        }
    }
    out
}

fn which(name: &str, h: &Path) -> bool {
    let mut dirs: Vec<PathBuf> = std::env::var_os("PATH").map(|p| std::env::split_paths(&p).collect()).unwrap_or_default();
    dirs.push(h.join(".local/bin"));
    dirs.iter().any(|d| fs::metadata(d.join(name)).map(|m| m.is_file() && m.permissions().mode() & 0o111 != 0).unwrap_or(false))
}

/// rl-wallpaper-engine, as the shell finds it (EngineRenderer.qml): the path
/// in Voidline's config.json, else on PATH or in ~/.local/bin.
fn rl_found(h: &Path) -> bool {
    let runnable = |p: &Path| fs::metadata(p).map(|m| m.is_file() && m.permissions().mode() & 0o111 != 0).unwrap_or(false);
    let cfg = std::env::var_os("XDG_CONFIG_HOME").map(PathBuf::from).unwrap_or_else(|| h.join(".config")).join("voidline/config.json");
    let own = fs::read_to_string(cfg).ok()
        .and_then(|t| serde_json::from_str::<Value>(&t).ok())
        .and_then(|v| v.get("engineProgram").and_then(|p| p.as_str()).map(str::to_owned))
        .filter(|p| !p.is_empty());
    own.map(|p| runnable(Path::new(&p))).unwrap_or(false) || which("rl-wallpaper-engine", h)
}

pub fn engine() -> (Value, Watch) {
    let h = home();
    let mut r = Renderers {
        video: ["/usr/lib/qt6/qml/QtMultimedia", "/usr/lib64/qt6/qml/QtMultimedia"].iter().any(|d| Path::new(d).is_dir()),
        scene: rl_found(&h),
        assets: false,
    };
    let (mut libs, mut items, mut engine, mut watch) = (Vec::new(), Vec::new(), None::<PathBuf>, Watch::new());
    for lib in libraries(&h) {
        let present = lib.join("steamapps").is_dir();
        let we = lib.join("steamapps/common/wallpaper_engine");
        let has = present && we.is_dir();
        libs.push(json!({ "path": norm(&lib), "present": present, "engine": has }));
        if !present { continue; }
        if has && engine.is_none() {
            r.assets = we.join("assets").is_dir();
            engine = Some(we.clone());
        }
        let workshop = lib.join("steamapps/workshop/content").join(WE_APP);
        if workshop.is_dir() {
            watch.push((workshop.clone(), "engine"));
            for f in sorted_dir(&workshop) { if f.is_dir() { items.push(describe(&f, "workshop", &r)); } }
        }
        if has {
            for (origin, sub) in [("default", "projects/defaultprojects"), ("mine", "projects/myprojects")] {
                let base = we.join(sub);
                if base.is_dir() {
                    if origin == "mine" { watch.push((base.clone(), "engine")); }
                    for f in sorted_dir(&base) { if f.is_dir() { items.push(describe(&f, origin, &r)); } }
                }
            }
        }
    }
    // Scenes read before the assets were found: look again.
    if engine.is_some() && r.assets {
        for i in items.iter_mut() {
            if i["kind"] == "scene" && i["reason"].as_str().unwrap_or("").starts_with("Scenes need the Wallpaper Engine app") {
                i["state"] = json!("ready");
                i["reason"] = json!("");
            }
        }
    }
    let assets = engine.as_ref().filter(|_| r.assets).map(|e| norm(&e.join("assets"))).unwrap_or_default();
    (json!({ "libraries": libs, "engine": engine.map(|e| norm(&e)).unwrap_or_default(), "assets": assets,
             "renderers": { "video": r.video, "scene": r.scene, "assets": r.assets }, "items": items }), watch)
}
