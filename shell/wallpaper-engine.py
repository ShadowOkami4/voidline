#!/usr/bin/env python3
"""Find Steam libraries and Wallpaper Engine backgrounds. Only reads, never writes.

Prints one JSON object:
  libraries: [{path, present, engine}]   every Steam library, on any drive
  engine:    path of the Wallpaper Engine install, or ""
  renderers: {video, scene}              what can draw which kind
  assets:    the assets folder scenes need ("" when Wallpaper Engine is missing)
  items:     [{id, title, kind, origin, dir, file, preview, state, reason, properties}]

properties are the wallpaper's own settings that linux-wallpaperengine can
override: [{key, type (bool|slider|combo|color|textinput), label, value, min,
max, step, options, condition}]; labels and decorations are left out. Headings
the author put between them ("<h1>HDR Settings") come as {key, type "group",
label, level 1|2, order}: the settings after one belong to it.

state is "ready" (Voidline can show it), "renderer" (found, but the program that
draws this kind is missing) or "unsupported" (cannot work on Linux, or broken).
"""
import json
import os
import re
import shutil
import struct
import sys
from pathlib import Path

WE_APP = "431960"
VIDEO = {".mp4", ".webm", ".mkv", ".mov", ".avi", ".m4v"}
IMAGE = {".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp"}


def steam_roots(home):
    data = Path(os.environ.get("XDG_DATA_HOME", home / ".local/share"))
    return [data / "Steam", home / ".steam/steam", home / ".steam/root",
            home / ".var/app/com.valvesoftware.Steam/.local/share/Steam",
            home / "snap/steam/common/.local/share/Steam"]


def libraries(home):
    """Every library Steam knows, including ones on other drives."""
    seen, out = set(), []

    def add(path):
        try:
            key = os.path.realpath(path)
        except OSError:
            key = str(path)
        if key in seen:
            return
        seen.add(key)
        out.append(Path(path))

    for root in steam_roots(home):
        if not (root / "steamapps").is_dir():
            continue
        add(root)
        for name in ("steamapps/libraryfolders.vdf", "config/libraryfolders.vdf"):
            try:
                text = (root / name).read_text(encoding="utf-8", errors="replace")
            except OSError:
                continue
            for m in re.finditer(r'"path"\s+"([^"]+)"', text):
                add(m.group(1).replace("\\\\", "\\"))
    return out


def project(folder):
    for name in ("project.json",):
        p = folder / name
        if p.is_file():
            try:
                return json.loads(p.read_text(encoding="utf-8-sig", errors="replace"))
            except (OSError, ValueError):
                return None
    return None


SETTABLE = {"bool", "slider", "combo", "color", "textinput", "file", "directory"}
# Wallpaper Engine's own label keys, for the few that come up often.
KNOWN = {"ui_browse_properties_scheme_color": None, "ui_browse_properties_alignment": "Alignment",
         "ui_browse_properties_scale": "Scale", "ui_browse_properties_volume": "Volume",
         "ui_browse_properties_rate": "Speed"}


def label_of(key, text):
    text = str(text or "")
    if text in KNOWN:
        return KNOWN[text]
    text = re.sub(r"<[^>]*>", " ", text).replace("&nbsp;", " ")
    if text.startswith("ui_"):
        text = re.sub(r"^ui_(browse_properties_)?", "", text).replace("_", " ").capitalize()
    text = re.sub(r"\s+", " ", text).strip(" -:")
    return text or key


def group_of(key, p):
    """A text entry that is a heading (<h1> to <h6>), or None for notes,
    spacers and pictures.

    Wallpaper Engine shows text entries as they are; authors use them as
    section titles. Pictures load from the internet and are left out, and
    their condition with them: a heading shown "instead of the picture" is
    shown always."""
    text = str(p.get("text") or "")
    heading = re.search(r"<h([1-6])\b", text, re.I)
    if not heading:
        return None             # notes, links, pictures: not a section title
    plain = re.sub(r"<[^>]*>", " ", text).replace("&nbsp;", " ")
    plain = re.sub(r"\s+", " ", plain).strip(" -:")
    if not plain or plain.startswith("ui_"):
        return None
    level = 1 if heading.group(1) == "1" else 2
    return {"key": key, "type": "group", "label": plain, "level": level,
            "order": p.get("order", 0), "condition": ""}


def properties(meta):
    out = []
    props = (meta.get("general") or {}).get("properties") or {}
    if not isinstance(props, dict):
        return out
    for key, p in props.items():
        if isinstance(p, dict) and p.get("type") == "text":
            heading = group_of(key, p)
            if heading:
                out.append(heading)
            continue
        if not isinstance(p, dict) or p.get("type") not in SETTABLE or key == "schemecolor":
            continue
        label = label_of(key, p.get("text"))
        if label is None:
            continue
        item = {"key": key, "type": p["type"], "label": label, "value": p.get("value"),
                "order": p.get("order", 0), "condition": str(p.get("condition") or "")}
        if p["type"] == "bool":
            item["value"] = p.get("value") in (True, 1, "1", "true")
        elif p["type"] == "slider":
            try:
                item.update(min=float(p.get("min", 0)), max=float(p.get("max", 1)),
                            step=float(p.get("step", 0) or (1 if not p.get("fraction", True) else 0.01)),
                            value=float(p.get("value", 0)))
            except (TypeError, ValueError):
                continue
        elif p["type"] == "combo":
            opts = [{"value": str(o.get("value")), "label": label_of(str(o.get("value")), o.get("label"))}
                    for o in p.get("options") or [] if isinstance(o, dict)]
            if not opts:
                continue
            item["options"] = opts
            item["value"] = str(p.get("value"))
        elif p["type"] == "color":
            item["value"] = str(p.get("value") or "0 0 0")
        else:
            item["value"] = str(p.get("value") or "")
        out.append(item)
    out.sort(key=lambda i: (i["order"], i["key"]))
    return out


def describe(folder, origin, renderers):
    meta = project(folder)
    item = {"id": folder.name, "title": folder.name, "kind": "unknown", "origin": origin,
            "dir": str(folder), "file": "", "preview": "", "state": "unsupported", "reason": "",
            "properties": [], "rating": "", "tags": []}
    if meta is None:
        item["reason"] = "No readable project.json (the download may be incomplete)."
        return item
    item["title"] = str(meta.get("title") or folder.name).strip()
    # The Workshop's age rating (Everyone, Questionable, Mature) and tags.
    item["rating"] = str(meta.get("contentrating") or "")
    item["tags"] = [str(t) for t in (meta.get("tags") or []) if isinstance(t, str)]
    preview = meta.get("preview")
    if preview and (folder / preview).is_file():
        item["preview"] = str(folder / preview)
    else:
        for p in sorted(folder.glob("preview.*")):
            item["preview"] = str(p)
            break
    kind = str(meta.get("type") or "").lower()
    file = meta.get("file")
    if not kind:
        # Older or preset items leave the type out; guess from what is there.
        if file and Path(str(file)).suffix.lower() in VIDEO:
            kind = "video"
        elif ((folder / "scene.json").is_file() or (folder / "scene.pkg").is_file()
              or (file and Path(str(file)).suffix.lower() == ".json") or (folder / "materials").is_dir()):
            kind = "scene"
        elif meta.get("dependency"):
            kind = "preset"
    item["kind"] = kind or "unknown"
    item["properties"] = properties(meta)
    if file:
        item["file"] = str(folder / str(file))

    if kind == "video":
        if not item["file"] or not Path(item["file"]).is_file():
            item["reason"] = "The video file is missing."
        elif renderers["video"]:
            item["state"] = "ready"
        else:
            item["state"] = "renderer"
            item["reason"] = "Needs the package qt6-multimedia to play videos."
    elif kind in ("scene", "web"):
        if not renderers["scene"]:
            item["state"] = "renderer"
            item["reason"] = ("Scenes need rl-wallpaper-engine, which was not found." if kind == "scene"
                              else "Web wallpapers need rl-wallpaper-engine, which was not found.")
        elif kind == "scene" and not renderers["assets"]:
            item["state"] = "renderer"
            item["reason"] = "Scenes need the Wallpaper Engine app from Steam installed (its assets folder)."
        else:
            item["state"] = "ready"
    elif kind == "application":
        item["reason"] = "Application wallpapers are Windows programs and cannot run here."
    elif kind == "preset":
        item["reason"] = "A preset for another wallpaper, not a wallpaper of its own."
    elif kind == "image" and item["file"] and Path(item["file"]).suffix.lower() in IMAGE:
        item["state"] = "ready"
    else:
        item["reason"] = "Unknown kind of wallpaper."
    return item


def rl_found(home):
    """rl-wallpaper-engine as the shell finds it (EngineRenderer.qml)."""
    runnable = lambda p: bool(p) and os.path.isfile(p) and os.access(p, os.X_OK)
    try:
        cfg = Path(os.environ.get("XDG_CONFIG_HOME") or Path(home) / ".config") / "voidline/config.json"
        own = json.loads(cfg.read_text()).get("engineProgram") or ""
    except (OSError, ValueError, AttributeError):
        own = ""
    return (runnable(own) or shutil.which("rl-wallpaper-engine") is not None
            or runnable(str(Path(home) / ".local/bin/rl-wallpaper-engine")))


def scan(home=None, qml_dirs=None):
    home = home or Path.home()
    qml_dirs = qml_dirs if qml_dirs is not None else [Path("/usr/lib/qt6/qml"), Path("/usr/lib64/qt6/qml")]
    renderers = {
        "video": any((d / "QtMultimedia").is_dir() for d in qml_dirs),
        "scene": rl_found(home),
    }
    renderers["assets"] = False
    libs, items, engine = [], [], ""
    for lib in libraries(home):
        present = (lib / "steamapps").is_dir()
        we = lib / "steamapps/common/wallpaper_engine"
        has_engine = present and we.is_dir()
        libs.append({"path": str(lib), "present": present, "engine": has_engine})
        if not present:
            continue
        if has_engine and not engine:
            engine = str(we)
            renderers["assets"] = (we / "assets").is_dir()
        workshop = lib / "steamapps/workshop/content" / WE_APP
        if workshop.is_dir():
            for folder in sorted(workshop.iterdir()):
                if folder.is_dir():
                    items.append(describe(folder, "workshop", renderers))
        if has_engine:
            for origin, sub in (("default", "projects/defaultprojects"), ("mine", "projects/myprojects")):
                base = we / sub
                if base.is_dir():
                    for folder in sorted(base.iterdir()):
                        if folder.is_dir():
                            items.append(describe(folder, origin, renderers))
    # Folders are read in order; the assets decide the state of scenes, so
    # look at them once more now that every library is known.
    if engine and renderers["assets"]:
        for i in items:
            if i["kind"] == "scene" and i["reason"].startswith("Scenes need the Wallpaper Engine app"):
                i["state"], i["reason"] = "ready", ""
    assets = str(Path(engine) / "assets") if engine and renderers["assets"] else ""
    return {"libraries": libs, "engine": engine, "assets": assets, "renderers": renderers, "items": items}


# ---- a corrected copy of the Wallpaper Engine assets for linux-wallpaperengine ----
# Some shaders of current Wallpaper Engine versions do not build in
# linux-wallpaperengine. Voidline keeps a copy of the assets folder in its cache
# with those files corrected and hands that to the renderer; Steam's own files
# stay as they are. The renderer does not follow links, so the copy is real;
# later runs copy only what changed.

SOFTBLEND = """// Voidline: linux-wallpaperengine places this file above the shader's own
// depth sampler, which then does not exist yet, and the whole particle system
// (snow, fog, dust) fails. Without it, particles are drawn fully instead of
// fading where they meet the scene.
#include "common_depth.h"

uniform float g_SoftBlendDistance; // {"material":"ui_editor_properties_soft_blend_distance","default":1.0,"range":[0.01,4],"require":{"SOFTBLENDING":1}}

float ComputeSoftBlend(vec4 screenCoord)
{
\treturn 1.0;
}
"""


def fix_softblend(text):
    return SOFTBLEND if "SOFTBLEND_DEPTH_SAMPLER" in text and "ComputeSoftBlend" in text else text


FIXES = {"shaders/common_softblending.h": fix_softblend}


def prepare_assets(src, dst):
    src, dst = Path(src), Path(dst)
    if not src.is_dir():
        return ""
    dst.mkdir(parents=True, exist_ok=True)
    seen = set()
    for folder, dirs, files in os.walk(src):
        rel = Path(folder).relative_to(src)
        (dst / rel).mkdir(parents=True, exist_ok=True)
        for name in files:
            r = rel / name
            seen.add(str(r))
            a, b = src / r, dst / r
            if str(r) in FIXES:
                try:
                    text = FIXES[str(r)](a.read_text(encoding="utf-8", errors="replace"))
                    if not b.is_file() or b.read_text(encoding="utf-8", errors="replace") != text:
                        b.write_text(text, encoding="utf-8")
                except OSError:
                    pass
                continue
            sa = a.stat()
            try:
                sb = b.stat()
                if sb.st_size == sa.st_size and int(sb.st_mtime) == int(sa.st_mtime):
                    continue
            except OSError:
                pass
            shutil.copy2(a, b)
    # Files gone from Steam go from the copy too.
    for folder, dirs, files in os.walk(dst, topdown=False):
        rel = Path(folder).relative_to(dst)
        for name in files:
            if str(rel / name) not in seen:
                (Path(folder) / name).unlink()
        if folder != str(dst) and not os.listdir(folder):
            os.rmdir(folder)
    return str(dst)


# ---- scenes linux-wallpaperengine cannot draw as they are ----------------------
# Particle systems can carry "children": further systems that start with them
# (the fog of a snowstorm). linux-wallpaperengine reads them but never draws
# them. For such a scene Voidline keeps a copy in its cache where every child
# that simply runs along ("static") is an object of its own, with the parent's
# visibility switch, so the scene's settings keep working.

def read_pkg(path):
    b = Path(path).read_bytes()
    u32 = lambda o: struct.unpack_from("<I", b, o)[0]
    n = u32(0)
    magic, o = b[4:4 + n], 4 + n
    count, o = u32(o), o + 4
    entries = []
    for _ in range(count):
        ln = u32(o)
        name = b[o + 4:o + 4 + ln].decode("utf-8", "replace")
        o += 4 + ln
        entries.append((name, u32(o), u32(o + 4)))
        o += 8
    return magic, [(name, b[o + off:o + off + ln]) for name, off, ln in entries]


def write_pkg(path, magic, files):
    head = struct.pack("<I", len(magic)) + magic + struct.pack("<I", len(files))
    offset, body = 0, b""
    for name, data in files:
        raw = name.encode("utf-8")
        head += struct.pack("<I", len(raw)) + raw + struct.pack("<II", offset, len(data))
        offset += len(data)
    Path(path).write_bytes(head + b"".join(d for _, d in files))


def vec(text):
    try:
        v = [float(x) for x in str(text).split()]
    except ValueError:
        v = []
    return (v + [0.0, 0.0, 0.0])[:3]


def flatten_children(scene, read):
    """Adds the children of particle systems as objects; True if any were added."""
    objects = scene.get("objects")
    if not isinstance(objects, list):
        return False
    next_id = max([o.get("id", 0) for o in objects if isinstance(o.get("id"), int)] + [0]) + 100000
    added = []
    for obj in objects:
        particle = obj.get("particle") if isinstance(obj, dict) else None
        if not isinstance(particle, str):
            continue
        try:
            system = json.loads(read(particle))
        except (KeyError, ValueError, TypeError):
            continue
        for child in system.get("children") or []:
            if not isinstance(child, dict) or child.get("type", "static") != "static":
                continue
            file = child.get("particle") or child.get("name")
            if not isinstance(file, str) or not file.endswith(".json"):
                continue
            copy = {k: v for k, v in obj.items() if k not in ("id", "name", "particle", "origin", "dependencies")}
            base, off = vec(obj.get("origin", "0 0 0")), vec(child.get("origin", "0 0 0"))
            copy.update(id=next_id, name=str(obj.get("name", "")) + " · " + Path(file).stem,
                        particle=file, origin=" ".join("%.5f" % (a + b) for a, b in zip(base, off)))
            next_id += 1
            added.append(copy)
    objects.extend(added)
    return bool(added)


def prepare_scene(folder, cache):
    folder = Path(folder)
    pkg, loose = folder / "scene.pkg", folder / "scene.json"
    try:
        if pkg.is_file():
            magic, files = read_pkg(pkg)
            table = dict(files)
            read = lambda name: table.get(name) if name in table else (folder / name).read_bytes()
            scene = json.loads(table["scene.json"])
        elif loose.is_file():
            read = lambda name: (folder / name).read_bytes()
            scene = json.loads(loose.read_text(encoding="utf-8-sig"))
        else:
            return str(folder)
    except (OSError, KeyError, ValueError, struct.error):
        return str(folder)
    if not flatten_children(scene, read):
        return str(folder)
    out = Path(cache) / folder.name
    stamp = "%d %d" % (int(folder.stat().st_mtime), int((pkg if pkg.is_file() else loose).stat().st_mtime))
    if (out / ".voidline").is_file() and (out / ".voidline").read_text() == stamp:
        return str(out)
    if out.exists():
        shutil.rmtree(out)
    shutil.copytree(folder, out, ignore=shutil.ignore_patterns("scene.pkg"))
    text = json.dumps(scene).encode("utf-8")
    if pkg.is_file():
        write_pkg(out / "scene.pkg", magic, [(n, text if n == "scene.json" else d) for n, d in files])
    else:
        (out / "scene.json").write_bytes(text)
    (out / ".voidline").write_text(stamp)
    return str(out)


if __name__ == "__main__":
    cache_home = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "voidline"
    if len(sys.argv) == 3 and sys.argv[1] == "--prepare-scene":
        print(prepare_scene(sys.argv[2], cache_home / "wallpaperengine-scenes"))
    elif len(sys.argv) == 3 and sys.argv[1] == "--prepare-assets":
        cache = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "voidline/wallpaperengine-assets"
        print(prepare_assets(sys.argv[2], cache))
    else:
        json.dump(scan(), sys.stdout, ensure_ascii=False)
