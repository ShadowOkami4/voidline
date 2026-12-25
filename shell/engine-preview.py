#!/usr/bin/env python3
"""Previews of Wallpaper Engine wallpapers as they look with your settings.

The preview a workshop item ships with (preview.gif/jpg) shows its defaults.
A scene with changed properties (colours, toggles, counts) looks different,
so this renders it once with the saved properties and keeps that picture:

  ~/.config/voidline/previews/<workshop id>.png    the picture
  ~/.config/voidline/previews/<workshop id>.json   which settings it shows

  engine-preview.py list            one JSON line per workshop item
  engine-preview.py info <dir>      one JSON line for <dir>
  engine-preview.py capture <dir>   render <dir> with its saved settings

VOIDLINE_CONF overrides the config folder (the prototype runs on a private
copy of the config but keeps the pictures in the real folder).

Rendering: rl-wallpaper-engine draws the scene or web wallpaper offscreen
(--offscreen 1280x720 --snapshot, about a second; web wallpapers in an
invisible window), with Wallpaper Engine's config.json from Windows and
then your settings, as the shell's renderer does. Videos need none: their
frames do not depend on settings. Reads config.json, never writes it.
"""
from pathlib import Path
import glob, hashlib, importlib.util, json, os, shutil, signal, subprocess, sys, time

HOME = os.path.expanduser("~")
CONF = os.environ.get("VOIDLINE_CONF") or os.path.join(os.environ.get("XDG_CONFIG_HOME") or HOME + "/.config", "voidline")
OUT = os.path.join(CONF, "previews")
CACHE = HOME + "/.cache/voidline"
WORKSHOP = os.environ.get("VOIDLINE_WORKSHOP") or HOME + "/.local/share/Steam/steamapps/workshop/content/431960"


def settings():
    try:
        return json.load(open(CONF + "/config.json")).get("wallpaperSettings", {})
    except Exception:
        return {}


def value(v):  # as the shell's renderer hands them over
    return ("1" if v else "0") if isinstance(v, bool) else str(v)


def props_of(d):
    return settings().get(d.rstrip("/"), {}).get("props", {}) or {}


def digest(props):
    return hashlib.sha1(json.dumps({k: value(v) for k, v in props.items()}, sort_keys=True).encode()).hexdigest()[:12]


def item(d):
    d = d.rstrip("/")
    wid = os.path.basename(d)
    p = json.load(open(d + "/project.json"))
    props = props_of(d)
    shot, meta = OUT + "/" + wid + ".png", OUT + "/" + wid + ".json"
    fresh, taken = False, 0
    if os.path.exists(shot) and os.path.exists(meta):
        m = json.load(open(meta))
        fresh, taken = m.get("props") == digest(props), m.get("taken", 0)
    return {"kind": "engine", "id": wid, "dir": d, "name": p.get("title", "").strip(), "type": p.get("type", "").lower(),
            "thumb": d + "/" + p["preview"] if p.get("preview") else "", "shot": shot if os.path.exists(shot) else "",
            "fresh": fresh, "taken": taken, "changed": len(props)}


def program():
    """rl-wallpaper-engine as the shell finds it (EngineRenderer.qml)."""
    runnable = lambda p: bool(p) and os.path.isfile(p) and os.access(p, os.X_OK)
    try:
        own = json.load(open(CONF + "/config.json")).get("engineProgram") or ""
    except Exception:
        own = ""
    for p in (own, shutil.which("rl-wallpaper-engine"), HOME + "/.local/bin/rl-wallpaper-engine"):
        if runnable(p):
            return p
    return ""


def engine_dir():
    """Wallpaper Engine's folder from Steam (wallpaper-engine.py finds it)."""
    try:
        spec = importlib.util.spec_from_file_location("wpe", os.path.join(os.path.dirname(os.path.abspath(__file__)), "wallpaper-engine.py"))
        wpe = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(wpe)
        for lib in wpe.libraries(Path(HOME)):
            we = os.path.join(str(lib), "steamapps/common/wallpaper_engine")
            if os.path.isdir(we):
                return we
    except Exception:
        pass
    return ""


def capture(d):
    d = d.rstrip("/")
    wid = os.path.basename(d)
    info = item(d)
    if info["type"] == "video":
        print(json.dumps({"ok": False, "why": "video"})); return 1
    prog = program()
    if not prog:
        print(json.dumps({"ok": False, "why": "rl-wallpaper-engine not found"})); return 1
    props = props_of(d)
    os.makedirs(OUT, exist_ok=True)
    tmp = OUT + "/." + wid + ".png"
    if os.path.exists(tmp):
        os.remove(tmp)
    # Scenes are drawn at a moment of their own clock, so 8 s costs nothing
    # and is past most intros (characters fading in, hair settling); a web
    # page runs in real time, 2 s after it loaded.
    when = "2" if info["type"] == "web" else "8"
    cmd = [prog, d, "--offscreen", "1280x720", "--time", when, "--snapshot", tmp, "--silent"]
    we = engine_dir()
    if we and os.path.isdir(we + "/assets"):
        cmd += ["--assets", we + "/assets"]
    if we and os.path.isfile(we + "/config.json"):
        cmd += ["--we-config", we + "/config.json"]
    for k, v in props.items():
        cmd += ["--set", k + "=" + value(v)]
    r = subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, start_new_session=True)
    try:
        _, err = r.communicate(timeout=45)
    except subprocess.TimeoutExpired:
        try: os.killpg(r.pid, signal.SIGKILL)
        except Exception: pass
        err = b""
    if not os.path.exists(tmp) or os.path.getsize(tmp) == 0:
        why = next((l[len("voidline: error "):] for l in err.decode(errors="replace").splitlines() if l.startswith("voidline: error ")), "no picture")
        print(json.dumps({"ok": False, "why": why})); return 1
    os.replace(tmp, OUT + "/" + wid + ".png")
    json.dump({"props": digest(props), "taken": int(time.time())}, open(OUT + "/" + wid + ".json", "w"))
    print(json.dumps({"ok": True, "shot": OUT + "/" + wid + ".png"}))
    return 0


if __name__ == "__main__":
    if len(sys.argv) > 2 and sys.argv[1] == "capture":
        sys.exit(capture(sys.argv[2]))
    if len(sys.argv) > 2 and sys.argv[1] == "info":
        try:
            print(json.dumps(item(sys.argv[2])))
        except Exception:
            sys.exit(1)
        sys.exit(0)
    used = set(k.rstrip("/") for k in settings())
    dirs = sorted(glob.glob(WORKSHOP + "/*/"))
    # the ones with your settings first, then the rest
    dirs = sorted(dirs, key=lambda d: d.rstrip("/") not in used)
    for d in dirs[:16]:
        try:
            print(json.dumps(item(d)))
        except Exception:
            pass
