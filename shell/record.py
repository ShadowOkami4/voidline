#!/usr/bin/env python3
"""Screen recording for Voidline's recording widget and shortcut.

    record.py SOURCE [--mic] [--audio] [--cursor] [--screens N]

SOURCE is "screen" (with more than one screen you click the one to record),
"area" (drag it out) or "window" (click a window; on Hyprland the open
windows are offered as boxes). --output NAME (a whole screen) or
--geometry X,Y,W,H (an area, in the compositor's layout) give what to record
when it is already picked (the shell's own picker): nothing is asked then. --mic and --audio add the default microphone
and what you hear; both together are mixed into one track. --cursor draws
the pointer.

gpu-screen-recorder is used when it is installed (it can leave the pointer
out and mixes sound itself); otherwise wf-recorder, which always shows the
pointer and takes one sound source: for both, a temporary PipeWire mix
(a null sink with two loopbacks) is made and removed again afterwards.

Prints the file's path on the first line once recording starts, "cancel"
when the pick was cancelled. Stops on SIGINT or SIGTERM and finishes the
file.
"""
import json
import os
import shutil
import signal
import subprocess
import sys
import time


def run(cmd):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=30).stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return ""


def videos():
    d = os.environ.get("VOIDLINE_REC_DIR") or os.path.join(run(["xdg-user-dir", "VIDEOS"]) or os.path.expanduser("~/Videos"), "Recordings")
    os.makedirs(d, exist_ok=True)
    return os.path.join(d, time.strftime("Recording %Y-%m-%d %H-%M-%S.mp4"))


def slurp(args, boxes=None):
    """Geometry as (x, y, w, h), or None when cancelled."""
    try:
        p = subprocess.run(["slurp", "-f", "%x %y %w %h %o"] + args, input=boxes, capture_output=True, text=True)
    except OSError:
        return None
    if p.returncode != 0 or not p.stdout.strip():
        return None
    f = p.stdout.split()
    return (int(f[0]), int(f[1]), int(f[2]), int(f[3]), f[4] if len(f) > 4 else "")


def focused():
    """The screen with the focus (Hyprland, niri), or ""."""
    try:
        if os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"):
            return next((m["name"] for m in json.loads(run(["hyprctl", "monitors", "-j"]) or "[]") if m.get("focused")), "")
        if os.environ.get("NIRI_SOCKET"):
            return json.loads(run(["niri", "msg", "--json", "focused-output"]) or "{}").get("name", "")
    except (ValueError, KeyError, TypeError):
        pass
    return ""


def window_boxes():
    """The visible windows as slurp boxes (Hyprland); None elsewhere."""
    if not os.environ.get("HYPRLAND_INSTANCE_SIGNATURE") or not shutil.which("hyprctl"):
        return None
    try:
        clients = json.loads(run(["hyprctl", "clients", "-j"]) or "[]")
        active = {m["activeWorkspace"]["id"] for m in json.loads(run(["hyprctl", "monitors", "-j"]) or "[]")}
    except (ValueError, KeyError):
        return None
    lines = [f'{c["at"][0]},{c["at"][1]} {c["size"][0]}x{c["size"][1]}'
             for c in clients if c.get("mapped") and not c.get("hidden") and c.get("workspace", {}).get("id") in active]
    return "\n".join(lines) + "\n" if lines else None


def main():
    a = sys.argv[1:]
    source = a[0] if a else "screen"
    mic, audio, cursor = "--mic" in a, "--audio" in a, "--cursor" in a
    screens = int(a[a.index("--screens") + 1]) if "--screens" in a else 1
    picked_out = a[a.index("--output") + 1] if "--output" in a else ""
    picked_geo = a[a.index("--geometry") + 1] if "--geometry" in a else ""

    geo = None
    if picked_out:
        geo = (0, 0, 0, 0, picked_out)
        source = "screen"
    elif picked_geo:
        try:
            x, y, w, h = (int(float(v)) for v in picked_geo.split(","))
        except ValueError:
            print("fail", flush=True)
            return
        # Encoders want even sizes.
        geo = (x, y, max(2, w - w % 2), max(2, h - h % 2), "")
        source = "area"
    elif source == "area":
        geo = slurp([])
    elif source == "window":
        boxes = window_boxes()
        geo = slurp(["-r"], boxes) if boxes else slurp([])
    elif screens > 1:
        geo = slurp(["-o"])
    if source != "screen" or screens > 1 or picked_out or picked_geo:
        if geo is None:
            print("cancel", flush=True)
            return

    out = videos()
    gsr = shutil.which("gpu-screen-recorder")
    modules = []
    if gsr:
        cmd = [gsr, "-f", "60", "-o", out, "-cursor", "yes" if cursor else "no"]
        if geo and source == "screen" and geo[4]:
            cmd += ["-w", geo[4]]
        elif geo:
            cmd += ["-w", "region", "-region", f"{geo[2]}x{geo[3]}+{geo[0]}+{geo[1]}"]
        else:
            cmd += ["-w", "screen"]
        sound = "|".join(([ "default_output"] if audio else []) + (["default_input"] if mic else []))
        if sound:
            cmd += ["-a", sound]
    else:
        cmd = ["wf-recorder", "-y", "-f", out]
        if geo and source == "screen" and geo[4]:
            cmd += ["-o", geo[4]]
        elif geo:
            cmd += ["-g", f"{geo[0]},{geo[1]} {geo[2]}x{geo[3]}"]
        else:
            name = focused()
            if name:
                cmd += ["-o", name]
        device = ""
        if mic and audio:
            sink = run(["pactl", "get-default-sink"])
            src = run(["pactl", "get-default-source"])
            m = run(["pactl", "load-module", "module-null-sink", "sink_name=voidline_rec",
                     "sink_properties=device.description=Voidline-Recording"])
            if m:
                modules.append(m)
                for s in (sink + ".monitor", src):
                    l = run(["pactl", "load-module", "module-loopback", f"source={s}", "sink=voidline_rec", "latency_msec=20"])
                    if l:
                        modules.append(l)
                device = "voidline_rec.monitor"
        elif audio:
            device = run(["pactl", "get-default-sink"]) + ".monitor"
        elif mic:
            device = run(["pactl", "get-default-source"])
        if device:
            cmd.append("--audio=" + device)

    try:
        # Its own output goes to stderr: the first line on stdout is the file.
        proc = subprocess.Popen(cmd, stdin=subprocess.DEVNULL, stdout=sys.stderr)
    except OSError:
        for m in reversed(modules):
            run(["pactl", "unload-module", m])
        print("fail", flush=True)
        return
    print(out, flush=True)

    def stop(*_):
        if proc.poll() is None:
            proc.send_signal(signal.SIGINT)
    signal.signal(signal.SIGINT, stop)
    signal.signal(signal.SIGTERM, stop)
    proc.wait()
    for m in reversed(modules):
        run(["pactl", "unload-module", m])


if __name__ == "__main__":
    main()
