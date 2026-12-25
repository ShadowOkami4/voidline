#!/usr/bin/env python3
"""Freezes the screens for the screenshot picker and lists what can be picked.

    shot-regions.py OUTDIR SCREENS_JSON

SCREENS_JSON: [{"name", "x", "y", "w", "h"}], the outputs in the compositor's
layout (logical pixels). Each screen is saved as OUTDIR/<name>.png (grim,
without the pointer). Printed as JSON:

    {"screens": [{"name", "file", ...}],
     "regions": [{"kind": "layer" | "window", "name", "detail", "ns",
                  "x", "y", "w", "h"}]}

Regions are in the same layout coordinates. On Hyprland: the shell's own
surfaces (bar, dock, notifications, ...) and the windows on the workspaces in
view. Elsewhere only the screens; the shell adds its open panels itself.
"""
import json
import os
import shutil
import subprocess
import sys

# The shell's surfaces worth picking, by layer namespace, with their names.
LAYERS = {
    "voidline-bar": "Bar",
    "voidline-dock": "Dock",
    "voidline-notifications": "Notifications",
    "voidline-osd": "On-screen display",
    "voidline-keyboard": "On-screen keyboard",
    "voidline-auth": "Password prompt",
    "voidline-pair": "Pairing",
    "voidline-openwith": "Open with",
    "voidline-share": "Screen sharing",
    "voidline-reload": "Reload notice",
    "voidline-welcome": "Welcome",
    "voidline-games": "Games",
}


def run_json(cmd):
    try:
        out = subprocess.run(cmd, capture_output=True, text=True, timeout=3)
        return json.loads(out.stdout) if out.returncode == 0 else None
    except (OSError, ValueError, subprocess.TimeoutExpired):
        return None


def hyprland_regions():
    regions = []
    layers = run_json(["hyprctl", "-j", "layers"]) or {}
    for mon in layers.values():
        for level in (mon.get("levels") or {}).values():
            for l in level:
                ns = l.get("namespace", "")
                if ns in LAYERS and l.get("w", 0) > 8 and l.get("h", 0) > 8:
                    regions.append({"kind": "layer", "name": LAYERS[ns], "detail": ns, "ns": ns,
                                    "x": l["x"], "y": l["y"], "w": l["w"], "h": l["h"]})
                elif ns == "voidline-panel":
                    # Where the panels' host sits: the shell places its panels in it.
                    regions.append({"kind": "host", "name": "", "detail": ns, "ns": ns,
                                    "x": l["x"], "y": l["y"], "w": l["w"], "h": l["h"]})
    monitors = run_json(["hyprctl", "-j", "monitors"]) or []
    shown = set()
    for m in monitors:
        shown.add((m.get("activeWorkspace") or {}).get("id"))
        shown.add((m.get("specialWorkspace") or {}).get("id"))
    shown.discard(None)
    shown.discard(0)
    for c in run_json(["hyprctl", "-j", "clients"]) or []:
        if not c.get("mapped") or c.get("hidden"):
            continue
        if (c.get("workspace") or {}).get("id") not in shown:
            continue
        (x, y), (w, h) = c.get("at", [0, 0]), c.get("size", [0, 0])
        if w < 8 or h < 8:
            continue
        name = c.get("class") or c.get("initialClass") or "Window"
        regions.append({"kind": "window", "name": name, "detail": c.get("title", ""), "ns": "",
                        "x": x, "y": y, "w": w, "h": h, "floating": bool(c.get("floating"))})
    return regions


def main():
    out, screens = sys.argv[1], json.loads(sys.argv[2])
    os.makedirs(out, exist_ok=True)
    for f in os.listdir(out):
        if f.endswith(".png"):
            os.remove(os.path.join(out, f))
    if not shutil.which("grim"):
        print(json.dumps({"error": "grim"}))
        return 2
    done = []
    for s in screens:
        f = os.path.join(out, s["name"] + ".png")
        if subprocess.run(["grim", "-o", s["name"], f], capture_output=True).returncode == 0:
            done.append(dict(s, file=f))
    regions = hyprland_regions() if os.environ.get("HYPRLAND_INSTANCE_SIGNATURE") else []
    print(json.dumps({"screens": done, "regions": regions}))
    return 0 if done else 1


if __name__ == "__main__":
    sys.exit(main())
