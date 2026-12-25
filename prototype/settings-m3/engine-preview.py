#!/usr/bin/env python3
"""Previews of Wallpaper Engine wallpapers as they look with your settings.

The preview a workshop item ships with (preview.gif/jpg) shows its defaults.
A scene with changed properties (colours, toggles, counts) looks different,
so this renders it once with the saved properties and keeps that picture:

  ~/.config/voidline/previews/<workshop id>.png    the picture
  ~/.config/voidline/previews/<workshop id>.json   which settings it shows

  engine-preview.py list            one JSON line per workshop item
  engine-preview.py capture <dir>   render <dir> with its saved settings

VOIDLINE_CONF overrides the config folder (the prototype runs on a private
copy of the config but keeps the pictures in the real folder).

Rendering: linux-wallpaperengine in a small window, --screenshot after a
few frames, then it is stopped (about a second). Videos need none: their
frames do not depend on settings. Reads config.json, never writes it.
"""
import glob, hashlib, json, os, signal, subprocess, sys, time

HOME = os.path.expanduser("~")
CONF = os.environ.get("VOIDLINE_CONF") or os.path.join(os.environ.get("XDG_CONFIG_HOME") or HOME + "/.config", "voidline")
OUT = os.path.join(CONF, "previews")
CACHE = HOME + "/.cache/voidline"
WORKSHOP = "/mnt/games/SteamLibrary/steamapps/workshop/content/431960"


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


def capture(d):
    d = d.rstrip("/")
    wid = os.path.basename(d)
    info = item(d)
    if info["type"] == "video":
        print(json.dumps({"ok": False, "why": "video"})); return 1
    props = props_of(d)
    scene = CACHE + "/wallpaperengine-scenes/" + wid   # the shell's prepared copy, if there is one
    if not os.path.isdir(scene):
        scene = d
    os.makedirs(OUT, exist_ok=True)
    tmp = OUT + "/." + wid + ".png"
    if os.path.exists(tmp):
        os.remove(tmp)
    cmd = ["linux-wallpaperengine", "--window", "0x0x1280x720", "--fps", "30", "--silent", "--disable-mouse",
           "--screenshot", tmp, "--screenshot-delay", "60"]
    if os.path.isdir(CACHE + "/wallpaperengine-assets"):
        cmd += ["--assets-dir", CACHE + "/wallpaperengine-assets"]
    for k, v in props.items():
        cmd += ["--set-property", k + "=" + value(v)]
    cmd.append(scene)
    r = subprocess.Popen(cmd, cwd="/usr/bin", stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    end = time.time() + 20
    last = -1
    while time.time() < end:   # wait until the picture is written completely
        time.sleep(0.25)
        if os.path.exists(tmp):
            size = os.path.getsize(tmp)
            if size > 0 and size == last:
                break
            last = size
    try:
        os.killpg(r.pid, signal.SIGTERM); r.wait(5)
    except Exception:
        try: os.killpg(r.pid, signal.SIGKILL)
        except Exception: pass
    if not os.path.exists(tmp) or os.path.getsize(tmp) == 0:
        print(json.dumps({"ok": False, "why": "no picture"})); return 1
    os.replace(tmp, OUT + "/" + wid + ".png")
    json.dump({"props": digest(props), "taken": int(time.time())}, open(OUT + "/" + wid + ".json", "w"))
    print(json.dumps({"ok": True, "shot": OUT + "/" + wid + ".png"}))
    return 0


if __name__ == "__main__":
    if len(sys.argv) > 2 and sys.argv[1] == "capture":
        sys.exit(capture(sys.argv[2]))
    used = set(k.rstrip("/") for k in settings())
    dirs = sorted(glob.glob(WORKSHOP + "/*/"))
    # the ones with your settings first, then the rest
    dirs = sorted(dirs, key=lambda d: d.rstrip("/") not in used)
    for d in dirs[:16]:
        try:
            print(json.dumps(item(d)))
        except Exception:
            pass
