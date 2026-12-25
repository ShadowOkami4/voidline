#!/usr/bin/env python3
"""Steam launch options of a game, set from outside Steam.

    launchopts.py get APPID                current options, whether Steam runs,
                                           whether Voidline set them
    launchopts.py set APPID TEXT [--close] write TEXT as the game's options
    launchopts.py reset APPID [--close]    put back what was there before
                                           Voidline set them

The options live in userdata/<account>/config/localconfig.vdf. Steam keeps
that file in memory and writes it back when it quits, so it can only be
changed while Steam is closed: without --close a running Steam gives
{"error": "steam"}, and while a game runs {"error": "playing"}; with --close Steam is asked to shut down
(steam -shutdown), the file is written, and Steam is started again
(steam -silent).

Only the "LaunchOptions" value of the one game is touched. Before each write
the file is copied to ~/.local/state/voidline/launch-backup/, and the value it
had before Voidline first changed it is kept in launch-written.json, so reset
restores exactly that (or removes the value if there was none).
Prints one JSON object; {"error": ...} on failure.
"""
import json
import os
import re
import shutil
import subprocess
import sys
import time

STATE = os.path.join(os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state"), "voidline")
RECORD = os.path.join(STATE, "launch-written.json")
BACKUPS = os.path.join(STATE, "launch-backup")
ROOTS = (".local/share/Steam", ".steam/steam")


def steam_root():
    for r in ROOTS:
        p = os.path.join(os.path.expanduser("~"), r)
        if os.path.isdir(os.path.join(p, "userdata")):
            return p
    return None


def account(root):
    """The account last signed in (loginusers.vdf MostRecent), as userdata id."""
    try:
        text = open(os.path.join(root, "config", "loginusers.vdf"), encoding="utf-8", errors="replace").read()
    except OSError:
        text = ""
    best = None
    for m in re.finditer(r'"(\d{17})"\s*\{([^}]*)\}', text):
        sid, body = m.group(1), m.group(2)
        if re.search(r'"MostRecent"\s*"1"', body, re.I) or best is None:
            best = str(int(sid) - 76561197960265728)
    if best and os.path.isdir(os.path.join(root, "userdata", best)):
        return best
    ids = [d for d in os.listdir(os.path.join(root, "userdata")) if d.isdigit() and d != "0"]
    return ids[0] if len(ids) == 1 else None


def config_path():
    root = steam_root()
    if not root:
        return None
    acc = account(root)
    if not acc:
        return None
    p = os.path.join(root, "userdata", acc, "config", "localconfig.vdf")
    return p if os.path.isfile(p) else None


# ---- a small VDF tokenizer that keeps positions, so only one value changes ----

def tokens(text):
    """Yields (kind, value, start, end): kind is 'str', '{' or '}'."""
    i, n = 0, len(text)
    while i < n:
        c = text[i]
        if c.isspace():
            i += 1
        elif c == "/" and text.startswith("//", i):
            j = text.find("\n", i)
            i = n if j < 0 else j
        elif c in "{}":
            yield c, c, i, i + 1
            i += 1
        elif c == '"':
            j, out = i + 1, []
            while j < n and text[j] != '"':
                if text[j] == "\\" and j + 1 < n:
                    out.append({"n": "\n", "t": "\t"}.get(text[j + 1], text[j + 1]))
                    j += 2
                else:
                    out.append(text[j])
                    j += 1
            yield "str", "".join(out), i, j + 1
            i = j + 1
        else:
            j = i
            while j < n and not text[j].isspace() and text[j] not in '{}"':
                j += 1
            yield "str", text[i:j], i, j
            i = j


def find_app(text, appid):
    """(open, close) offsets of the game's block under …/Steam/apps, or None."""
    path, key, want = [], None, ["userlocalconfigstore", "software", "valve", "steam", "apps", str(appid)]
    for kind, val, s, e in tokens(text):
        if kind == "str":
            if key is None:
                key = val
            else:
                key = None
        elif kind == "{":
            path.append(((key or "").lower(), s))
            key = None
            if [p[0] for p in path] == want:
                depth = 0
                for k2, _, s2, e2 in tokens(text[s:]):
                    if k2 == "{":
                        depth += 1
                    elif k2 == "}":
                        depth -= 1
                        if depth == 0:
                            return s, s + s2
                return None
        else:
            if path:
                path.pop()
    return None


def get_value(text, appid):
    blk = find_app(text, appid)
    if not blk:
        return None, None, blk
    body_start = blk[0] + 1
    depth, key = 0, None
    for kind, val, s, e in tokens(text[body_start:blk[1]]):
        if kind == "{":
            depth += 1
            key = None
        elif kind == "}":
            depth -= 1
        elif depth == 0:
            if key is None:
                key = (val, s, e)
            else:
                if key[0].lower() == "launchoptions":
                    return val, (body_start + s, body_start + e), blk
                key = None
    return None, None, blk


def quote(v):
    return '"' + v.replace("\\", "\\\\").replace('"', '\\"') + '"'


def set_value(text, appid, value):
    """The text with the game's LaunchOptions set (None removes it)."""
    old, span, blk = get_value(text, appid)
    if span:
        if value is None:
            line_start = text.rfind("\n", 0, span[0])
            line_end = text.find("\n", span[1])
            return text[:line_start] + text[line_end:]
        return text[:span[0]] + quote(value) + text[span[1]:]
    if value is None:
        return text
    if not blk:
        raise LookupError("game")
    # Insert before the block's closing brace, indented like it plus one tab.
    close = blk[1]
    line_start = text.rfind("\n", 0, close) + 1
    indent = re.match(r"[ \t]*", text[line_start:close]).group(0)
    return text[:line_start] + indent + "\t" + quote("LaunchOptions") + "\t\t" + quote(value) + "\n" + text[line_start:]


# ---- Steam itself ----

def running(names):
    for pid in os.listdir("/proc"):
        if not pid.isdigit():
            continue
        try:
            if open("/proc/%s/comm" % pid).read().strip() in names:
                return True
        except OSError:
            pass
    return False


def steam_running():
    return running(("steam", "steamwebhelper"))


def game_running():
    """Steam starts every game under its reaper; closing Steam would end it."""
    return running(("reaper",))


def close_steam():
    subprocess.run(["steam", "-shutdown"], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                   stderr=subprocess.DEVNULL, timeout=20)
    for _ in range(90):
        if not steam_running():
            time.sleep(1)       # let it finish writing its files
            return True
        time.sleep(0.5)
    return False


def start_steam():
    subprocess.Popen(["steam", "-silent"], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                     stderr=subprocess.DEVNULL, start_new_session=True)


def load_record():
    try:
        return json.load(open(RECORD))
    except (OSError, ValueError):
        return {}


def write(appid, value, close, restore=False):
    cfg = config_path()
    if not cfg:
        return {"error": "nosteam"}
    was_running = steam_running()
    if was_running:
        if not close:
            return {"error": "steam"}
        if game_running():
            return {"error": "playing"}
        if not close_steam():
            return {"error": "steamclose"}
    try:
        text = open(cfg, encoding="utf-8").read()
        old, _, _ = get_value(text, appid)
        rec = load_record()
        if restore:
            if appid not in rec:
                return {"error": "notours"}
            value = rec[appid]["before"]
        try:
            new = set_value(text, appid, value)
        except LookupError:
            return {"error": "game"}
        os.makedirs(BACKUPS, exist_ok=True)
        shutil.copy2(cfg, os.path.join(BACKUPS, "localconfig-%s.vdf" % time.strftime("%Y%m%d-%H%M%S")))
        for old_copy in sorted(os.listdir(BACKUPS))[:-10]:
            os.remove(os.path.join(BACKUPS, old_copy))
        tmp = cfg + ".voidline"
        with open(tmp, "w", encoding="utf-8") as f:
            f.write(new)
        shutil.copymode(cfg, tmp)
        os.replace(tmp, cfg)
        if restore:
            rec.pop(appid, None)
        else:
            rec.setdefault(appid, {"before": old})
            rec[appid]["set"] = value
        os.makedirs(STATE, exist_ok=True)
        with open(RECORD, "w") as f:
            json.dump(rec, f, indent=1)
        return {"ok": True, "options": value or "", "restarted": was_running}
    finally:
        if was_running:
            start_steam()


def get(appid):
    cfg = config_path()
    if not cfg:
        return {"error": "nosteam"}
    text = open(cfg, encoding="utf-8", errors="replace").read()
    value, _, _ = get_value(text, appid)
    rec = load_record().get(appid)
    return {"options": value or "", "running": steam_running(),
            "ours": bool(rec) and rec.get("set") == value}


def main():
    a = [x for x in sys.argv[1:] if x != "--close"]
    close = "--close" in sys.argv[1:]
    if len(a) >= 2 and not a[1].isdigit():
        a = []
    if len(a) == 2 and a[0] == "get":
        r = get(a[1])
    elif len(a) == 3 and a[0] == "set":
        r = write(a[1], a[2], close)
    elif len(a) == 2 and a[0] == "reset":
        r = write(a[1], None, close, restore=True)
    else:
        r = {"error": "usage"}
    print(json.dumps(r))
    return 0


if __name__ == "__main__":
    sys.exit(main())
