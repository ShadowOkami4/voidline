#!/usr/bin/env python3
"""Game art for the game screen: Steam's own grid folder and SteamGridDB.

    gridart.py grid                       custom art in Steam's grid folder, by appid
    gridart.py find KIND APPID [FILTER..] art on SteamGridDB (needs its API key)
    gridart.py set KIND APPID SOURCE      put a picture (https URL from SteamGridDB
                                          or a local file) in Steam's grid folder
    gridart.py reset APPID [KIND]         take back what Voidline put there

KIND is cover (600 x 900), hero (3840 x 1240), logo or icon. FILTER is one of
official, alternate, material, no_logo, animated, nsfw (nsfw lets adult art in;
without it, it stays out).

Steam reads custom art from userdata/<account>/config/grid as <appid>p.png
(cover), <appid>_hero.png, <appid>_logo.png and <appid>_icon.png. Voidline
writes only those names, keeps a copy of any file it replaces and records
what it wrote, so "reset" removes only its own files and puts back the old
ones. The account is the one Steam marks as most recent in loginusers.vdf.
Output is one JSON object; errors as {"error": ...}.
"""
import json
import os
import re
import shutil
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import keys  # noqa: E402

HOME = os.path.expanduser("~")
ROOTS = [os.path.join(HOME, p) for p in (".local/share/Steam", ".steam/steam", ".var/app/com.valvesoftware.Steam/data/Steam")]
STATE = os.path.join(os.environ.get("XDG_STATE_HOME") or os.path.join(HOME, ".local/state"), "voidline")
RECORD = os.path.join(STATE, "grid-written.json")
BACKUP = os.path.join(STATE, "grid-backup")
SUFFIX = {"cover": "p", "hero": "_hero", "logo": "_logo", "icon": "_icon"}
EXTS = (".png", ".jpg", ".jpeg", ".webp")
API = "https://www.steamgriddb.com/api/v2/"
ID64 = 76561197960265728


def steam_root():
    for r in ROOTS:
        if os.path.isdir(os.path.join(r, "userdata")):
            return os.path.realpath(r)
    return ""


def account(root):
    """The userdata folder of the account Steam used last."""
    users = os.path.join(root, "userdata")
    try:
        found = [d for d in os.listdir(users) if d.isdigit()]
    except OSError:
        return ""
    best = ""
    try:
        text = open(os.path.join(root, "config", "loginusers.vdf"), encoding="utf-8", errors="replace").read()
        for m in re.finditer(r'"(\d{17})"\s*\{([^}]*)\}', text):
            acc = str(int(m.group(1)) - ID64)
            recent = re.search(r'"MostRecent"\s*"1"', m.group(2))
            if acc in found and (recent or not best):
                best = acc
    except OSError:
        pass
    if not best and len(found) == 1:
        best = found[0]
    return os.path.join(users, best) if best else ""


def grid_dir():
    root = steam_root()
    acc = account(root) if root else ""
    return os.path.join(acc, "config", "grid") if acc else ""


def load_record():
    try:
        with open(RECORD) as f:
            return json.load(f)
    except Exception:
        return {}


def save_record(rec):
    os.makedirs(STATE, exist_ok=True)
    tmp = RECORD + ".tmp"
    with open(tmp, "w") as f:
        json.dump(rec, f, indent=1)
    os.replace(tmp, RECORD)


def current(grid, appid, kind):
    for ext in EXTS:
        p = os.path.join(grid, appid + SUFFIX[kind] + ext)
        if os.path.isfile(p):
            return p
    return ""


def cmd_grid():
    grid = grid_dir()
    out = {}
    if grid and os.path.isdir(grid):
        for name in os.listdir(grid):
            m = re.fullmatch(r"(\d+)(p|_hero|_logo|_icon)\.(png|jpe?g|webp)", name, re.I)
            if not m:
                continue
            kind = {v: k for k, v in SUFFIX.items()}[m.group(2)]
            out.setdefault(m.group(1), {})[kind] = os.path.join(grid, name)
    mine = load_record()
    return {"grid": grid, "art": out, "mine": {a: sorted(k.keys()) for a, k in mine.items()}}


def api_get(path, params):
    key = keys.get("steamgriddb")
    if not key:
        return {"error": "nokey"}
    url = API + path + ("?" + urllib.parse.urlencode(params) if params else "")
    req = urllib.request.Request(url, headers={"Authorization": "Bearer " + key, "User-Agent": "Voidline"})
    try:
        with urllib.request.urlopen(req, timeout=20) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:
        if e.code in (401, 403):
            return {"error": "denied"}
        if e.code == 404:
            return {"success": True, "data": []}
        return {"error": "HTTP %d" % e.code}
    except Exception:
        return {"error": "network"}


def cmd_find(kind, appid, filters):
    if kind not in SUFFIX or not appid.isdigit():
        return {"error": "usage"}
    path = {"cover": "grids", "hero": "heroes", "logo": "logos", "icon": "icons"}[kind] + "/steam/" + appid
    styles = {
        "cover": {"alternate", "blurred", "white_logo", "material", "no_logo"},
        "hero": {"alternate", "blurred", "material"},
        "logo": {"official", "white", "black", "custom"},
        "icon": {"official", "custom"},
    }[kind]
    want = [f for f in filters if f in styles]
    params = {"nsfw": "any" if "nsfw" in filters else "false", "humor": "any",
              "types": "animated" if "animated" in filters else "static"}
    if kind == "cover":
        params["dimensions"] = "600x900"
    if want:
        params["styles"] = ",".join(want)
    elif [f for f in filters if f in ("official", "alternate", "material", "no_logo")]:
        return {"items": []}   # that style does not exist for this kind
    d = api_get(path, params)
    if "error" in d:
        return d
    items = []
    for x in d.get("data") or []:
        url = x.get("url") or ""
        if not url.startswith("https://"):
            continue
        items.append({"id": x.get("id"), "url": url, "thumb": x.get("thumb") or url,
                      "w": x.get("width") or 0, "h": x.get("height") or 0, "style": x.get("style") or "",
                      "author": (x.get("author") or {}).get("name", "")})
    return {"items": items[:40]}


def allowed_url(u):
    p = urllib.parse.urlparse(u)
    return p.scheme == "https" and (p.hostname or "").endswith("steamgriddb.com")


def cmd_set(kind, appid, source):
    if kind not in SUFFIX or not appid.isdigit():
        return {"error": "usage"}
    grid = grid_dir()
    if not grid:
        return {"error": "nosteam"}
    os.makedirs(grid, exist_ok=True)
    # Fetch first: nothing in the grid folder changes if this fails.
    tmp = os.path.join(grid, ".voidline-" + appid + SUFFIX[kind] + ".part")
    try:
        if source.startswith("https://"):
            if not allowed_url(source):
                return {"error": "url"}
            req = urllib.request.Request(source, headers={"User-Agent": "Voidline"})
            with urllib.request.urlopen(req, timeout=60) as r, open(tmp, "wb") as f:
                shutil.copyfileobj(r, f)
        elif os.path.isfile(source):
            shutil.copyfile(source, tmp)
        else:
            return {"error": "source"}
        with open(tmp, "rb") as f:
            head = f.read(12)
    except Exception:
        if os.path.exists(tmp):
            os.remove(tmp)
        return {"error": "network"}
    ext = ".png" if head.startswith(b"\x89PNG") else ".jpg" if head[:3] == b"\xff\xd8\xff" else ".webp" if head[8:12] == b"WEBP" else ""
    if not ext:
        os.remove(tmp)
        return {"error": "format"}
    rec = load_record()
    mine = rec.setdefault(appid, {})
    # Whatever is there now under this name: keep a copy unless Voidline put it there.
    for e in EXTS:
        old = os.path.join(grid, appid + SUFFIX[kind] + e)
        if not os.path.isfile(old):
            continue
        if mine.get(kind, {}).get("file") != old:
            os.makedirs(BACKUP, exist_ok=True)
            keep = os.path.join(BACKUP, "%s-%d-%s" % (appid, int(time.time()), os.path.basename(old)))
            shutil.copy2(old, keep)
            mine.setdefault(kind, {}).setdefault("replaced", []).append({"file": old, "copy": keep})
        os.remove(old)
    dest = os.path.join(grid, appid + SUFFIX[kind] + ext)
    os.replace(tmp, dest)
    entry = mine.setdefault(kind, {})
    entry["file"] = dest
    entry["source"] = source if source.startswith("https://") else "file"
    save_record(rec)
    return {"ok": True, "file": dest}


def cmd_reset(appid, kind=""):
    rec = load_record()
    mine = rec.get(appid, {})
    done = []
    for k in ([kind] if kind else list(mine.keys())):
        e = mine.pop(k, None)
        if not e:
            continue
        f = e.get("file", "")
        if f and os.path.isfile(f):
            os.remove(f)
        for r in reversed(e.get("replaced", [])):
            if os.path.isfile(r.get("copy", "")) and not os.path.exists(r["file"]):
                shutil.copy2(r["copy"], r["file"])
        done.append(k)
    if not mine:
        rec.pop(appid, None)
    save_record(rec)
    return {"ok": True, "reset": done}


def main():
    a = sys.argv[1:]
    if not a:
        r = {"error": "usage"}
    elif a[0] == "grid":
        r = cmd_grid()
    elif a[0] == "find" and len(a) >= 3:
        r = cmd_find(a[1], a[2], a[3:])
    elif a[0] == "set" and len(a) == 4:
        r = cmd_set(a[1], a[2], a[3])
    elif a[0] == "reset" and len(a) >= 2:
        r = cmd_reset(a[1], a[2] if len(a) > 2 else "")
    else:
        r = {"error": "usage"}
    print(json.dumps(r))
    return 0


if __name__ == "__main__":
    sys.exit(main())
