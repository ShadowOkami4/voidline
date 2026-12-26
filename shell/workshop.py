#!/usr/bin/env python3
"""Search the Steam Workshop of Wallpaper Engine (app 431960).

    workshop.py search SORT TEXT [--ratings=Everyone,Questionable,Mature] TAGS...
    workshop.py subscribe ID          subscribe with your key; the running Steam
                                      client is told to download it
    workshop.py unsubscribe ID        unsubscribe; Steam removes the files
    workshop.py status ID...          per item: ready | downloading | waiting

SORT is top (trending), new or subs (most subscribed). TAGS are Workshop
tags that must all match (e.g. Scene, Anime, "1920 x 1080"); "Everyone" is
added, so only items rated for everyone come back. --ratings names the age
ratings to show instead, as Wallpaper Engine's filter does; the ones left
out are excluded in the query and again here.

Needs a Steam Web API key (steamcommunity.com/dev/apikey), kept by keys.py;
the key is read here and never printed. Prints one JSON object:
{"items": [{id, title, preview, type, tags, subs}], "total": n} or
{"error": "nokey" | "network" | "denied" | "<message>"}.
Subscribing goes through IPublishedFileService/Subscribe with the same key
(notify_client asks the Steam client to download it now); Steam itself does
the download into <library>/steamapps/workshop/content/431960/<id>.
"""
import json
import os
import re
import sys
import urllib.error
import urllib.parse
import urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import keys  # noqa: E402

APP = 431960
API = "https://api.steampowered.com/IPublishedFileService/QueryFiles/v1/"
TYPES = ("Scene", "Video", "Web", "Application", "Preset")
# EPublishedFileQueryType
SORTS = {"top": 3, "new": 1, "subs": 9, "text": 12}
RATINGS = ("Everyone", "Questionable", "Mature")


def search(sort, text, tags):
    key = keys.get("steam-web-api")
    if not key:
        return {"error": "nokey"}
    ratings = ["Everyone"]
    for t in tags:
        if t.startswith("--ratings="):
            ratings = [r for r in t[10:].split(",") if r in RATINGS] or ["Everyone"]
    tags = [t for t in tags if t and not t.startswith("--ratings=")]
    # Required tags must all match, so one rating is required, several are
    # asked for by leaving out the others.
    excluded = [r for r in RATINGS if r not in ratings]
    if len(ratings) == 1:
        tags.append(ratings[0])
    params = {
        "key": key, "appid": APP, "numperpage": 30, "page": 1,
        "query_type": SORTS["text"] if text else SORTS.get(sort, 3),
        "return_tags": 1, "return_previews": 0, "return_short_description": 0,
        "match_all_tags": 1, "strip_description_bbcode": 1,
    }
    if sort == "top" and not text:
        params["days"] = 30
        params["include_recent_votes_only"] = 0
    if text:
        params["search_text"] = text
    for i, t in enumerate(tags):
        params["requiredtags[%d]" % i] = t
    if len(ratings) > 1:
        for i, t in enumerate(excluded):
            params["excludedtags[%d]" % i] = t
    url = API + "?" + urllib.parse.urlencode(params)
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "Voidline"})
        with urllib.request.urlopen(req, timeout=20) as r:
            data = json.load(r)
    except urllib.error.HTTPError as e:
        return {"error": "denied" if e.code in (401, 403) else "HTTP %d" % e.code}
    except Exception:
        return {"error": "network"}
    resp = data.get("response") or {}
    items = []
    for d in resp.get("publishedfiledetails") or []:
        if d.get("result", 1) != 1:
            continue
        ts = [t.get("tag", "") for t in d.get("tags") or []]
        rating = next((t for t in ts if t in RATINGS), "")
        if rating not in ratings:
            continue
        kind = next((t for t in ts if t in TYPES), "")
        items.append({
            "id": str(d.get("publishedfileid", "")),
            "title": d.get("title") or "",
            "preview": d.get("preview_url") or "",
            "type": kind.lower(),
            "tags": ts,
            "rating": rating,
            "subs": int(d.get("lifetime_subscriptions") or d.get("subscriptions") or 0),
        })
    return {"items": items, "total": int(resp.get("total") or len(items))}


def subscribe(item, method="Subscribe"):
    key = keys.get("steam-web-api")
    if not key:
        return {"error": "nokey"}
    if not item.isdigit():
        return {"error": "usage"}
    data = urllib.parse.urlencode({"key": key, "publishedfileid": item, "list_type": 1, "appid": APP,
                                   "notify_client": 1, "include_dependencies": 1}).encode()
    try:
        req = urllib.request.Request("https://api.steampowered.com/IPublishedFileService/%s/v1/" % method,
                                     data=data, headers={"User-Agent": "Voidline"})
        with urllib.request.urlopen(req, timeout=20) as r:
            json.load(r)
    except urllib.error.HTTPError as e:
        return {"error": "denied" if e.code in (401, 403) else "HTTP %d" % e.code}
    except Exception:
        return {"error": "network"}
    return {"ok": True}


def libraries():
    """Every Steam library, from libraryfolders.vdf."""
    home = os.path.expanduser("~")
    out = []
    for root in (".local/share/Steam", ".steam/steam", ".var/app/com.valvesoftware.Steam/data/Steam"):
        root = os.path.join(home, root)
        if not os.path.isdir(os.path.join(root, "steamapps")):
            continue
        out.append(root)
        for name in ("steamapps/libraryfolders.vdf", "config/libraryfolders.vdf"):
            try:
                text = open(os.path.join(root, name), encoding="utf-8", errors="replace").read()
            except OSError:
                continue
            out += [m.replace("\\\\", "\\") for m in re.findall(r'"path"\s+"([^"]+)"', text)]
    seen, uniq = set(), []
    for p in out:
        r = os.path.realpath(p)
        if r not in seen:
            seen.add(r)
            uniq.append(p)
    return uniq


def status(ids):
    libs = libraries()
    out = {}
    for i in ids:
        state = "waiting"
        for lib in libs:
            ws = os.path.join(lib, "steamapps", "workshop")
            if os.path.isdir(os.path.join(ws, "downloads", str(APP), i)):
                state = "downloading"
                break
            if os.path.isfile(os.path.join(ws, "content", str(APP), i, "project.json")):
                state = "ready"
        out[i] = state
    return {"status": out}


def main():
    a = sys.argv[1:]
    if len(a) >= 2 and a[0] == "search":
        r = search(a[1], a[2] if len(a) > 2 else "", a[3:])
    elif len(a) == 2 and a[0] == "subscribe":
        r = subscribe(a[1])
    elif len(a) == 2 and a[0] == "unsubscribe":
        r = subscribe(a[1], "Unsubscribe")
    elif len(a) >= 2 and a[0] == "status":
        r = status(a[1:])
    else:
        r = {"error": "usage"}
    print(json.dumps(r))
    return 0


if __name__ == "__main__":
    sys.exit(main())
