"""Track individual GTK preferences and restore only the last values we wrote."""
from datetime import datetime
import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import sys
import tempfile

ROOT = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
STATE = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "voidline/app-theme.json"
BACKUP = STATE.parent / "theme-backup"
KEY = "gtk-application-prefer-dark-theme"
IMPORT = '@import "voidline.css";'
MARKER = "/* Written by Voidline (Settings > Apps & startup). Changes are overwritten. */"
# GTK 3 reads ~/.config/gtk-3.0/gtk.css only when an app starts, but it loads
# its theme again whenever the theme's name changes. So the GTK 3 colours are
# a small theme of two names (the second a link to the first) on top of the
# theme you had, and each new palette switches to the other name: open apps
# such as Thunar take the new colours at once.
THEMES = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share") / "themes"
NAMES = ("Voidline", "Voidline-reload")
IFACE = "org.gnome.desktop.interface"


def digest(text):
    return hashlib.sha256(text.encode()).hexdigest()


def write(path, text):
    if path.is_symlink() or path.parent.is_symlink():
        raise ValueError(f"refusing symlink {path}")
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as tmp:
        tmp.write(text.encode())
    try:
        if path.exists():
            os.chmod(tmp.name, stat.S_IMODE(path.stat().st_mode))
        os.replace(tmp.name, path)
    finally:
        Path(tmp.name).unlink(missing_ok=True)


def read(path):
    return path.read_bytes().decode() if path.exists() else ""


def backup():
    """Publish a complete snapshot once. Never refresh it from a later theme."""
    manifest = BACKUP / "theme.json"
    if BACKUP.exists() or BACKUP.is_symlink():
        if BACKUP.is_symlink() or not manifest.is_file() or manifest.is_symlink():
            raise ValueError("Invalid theme backup directory")
        info = json.loads(read(manifest))
        for name, fingerprint in info["files"].items():
            if fingerprint and digest(read(BACKUP / name)) != fingerprint:
                raise ValueError("Incomplete external theme backup")
        return
    BACKUP.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    stage = Path(tempfile.mkdtemp(dir=BACKUP.parent, prefix=".theme-"))
    try:
        info = {"created": datetime.now().astimezone().isoformat(),
                "settings": {}, "files": {}, "links": {}}
        for version in ("gtk-3.0", "gtk-4.0"):
            for name in ("settings.ini", "gtk.css", "voidline.css"):
                rel = version + "/" + name
                src = ROOT / rel
                if src.is_symlink() or src.parent.is_symlink():
                    link = src if src.is_symlink() else src.parent
                    info["links"][str(link.relative_to(ROOT))] = os.readlink(link)
                    continue
                info["files"][rel] = None
                if src.exists():
                    content = read(src)
                    write(stage / rel, content)
                    info["files"][rel] = digest(content)
        if shutil.which("gsettings"):
            for key in ("color-scheme", "gtk-theme", "icon-theme", "cursor-theme", "cursor-size"):
                result = subprocess.run(["gsettings", "get", "org.gnome.desktop.interface", key],
                                        capture_output=True, text=True)
                if result.returncode == 0:
                    info["settings"][key] = result.stdout.strip()
        write(stage / "theme.json", json.dumps(info, indent=2))
        stage.rename(BACKUP)
    finally:
        if stage.exists():
            shutil.rmtree(stage)


def scheme(state, value):
    if not shutil.which("gsettings"):
        return
    args = ["org.gnome.desktop.interface", "color-scheme"]
    result = subprocess.run(["gsettings", "get", *args], capture_output=True, text=True)
    if result.returncode:
        return
    current = result.stdout.strip()
    entry = state.get("scheme")
    if entry and current != entry["last"]:
        if value is None:
            state.pop("scheme")
        return
    if value is None and not entry:
        return
    new = ("'prefer-dark'" if value else "'prefer-light'") if value is not None else entry["old"]
    if new != current:
        subprocess.run(["gsettings", "set", *args, new], check=True)
        state["scheme"] = {"old": entry["old"] if entry else current, "last": new}
    if value is None:
        state.pop("scheme", None)


def settings(state, value):
    path = ROOT / "gtk-3.0/settings.ini"
    if path.is_symlink() or path.parent.is_symlink():
        return False
    created = not path.exists()
    text = read(path)
    section = re.search(r"(?ms)^\[Settings\][ \t]*\r?$(.*?)(?=^\[|\Z)", text)
    entries = list(re.finditer(r"(?m)^[ \t]*" + KEY + r"[ \t]*=[^\r\n]*", section[1])) if section else []
    entry = state.get("ini")
    current = entries[0][0] if entries else None
    if len(entries) > 1 or (entry and current != entry["last"]):
        if value is None:
            state.pop("ini", None)
        return False
    if value is None and not entry:
        return False
    new = f"{KEY}={int(value)}" if value is not None else entry["old"]
    if new == current:
        return False
    nl = "\r\n" if "\r\n" in text else "\n"
    if current is not None:
        start = section.start(1) + entries[0].start()
        end = start + len(current)
        if new is None and text.startswith(nl, end):
            end += len(nl)
        updated = text[:start] + (new or "") + text[end:]
    elif section:
        pos = section.start(1)
        updated = text[:pos] + "\n" + new + text[pos:]
    else:
        updated = text + (nl if text and not text.endswith("\n") else "") + "[Settings]" + nl + new + nl
    if value is None:
        if entry["header"] and updated.endswith(entry["header"]):
            updated = updated[:-len(entry["header"])]
        if not updated and entry["created"]:
            path.unlink()
        else:
            write(path, updated)
        state.pop("ini")
    else:
        write(path, updated)
        if not entry:
            entry = {"old": current, "created": created, "header": updated[len(text):].split(KEY)[0] if not section else ""}
        entry.update(last=new)
        state["ini"] = entry
    return True


def stylesheet(state, version, css, expected):
    folder = ROOT / version
    sheet, main = folder / "voidline.css", folder / "gtk.css"
    if any(p.is_symlink() for p in (folder, sheet, main)):
        return False
    existing, original = read(sheet), read(main)
    entry = state.get(version)
    if entry:
        if digest(existing) != entry["last"]:
            return False
    elif sheet.exists():
        # Migrate legacy generated files only if their full contents match.
        if existing != expected or not existing.startswith(MARKER) or not original.startswith(IMPORT + "\n"):
            return False
        entry = {"added": True, "created": False, "last": digest(existing)}
    if css is None:
        if not entry:
            return False
        if entry["added"]:
            lines = original.splitlines(keepends=True)
            indices = [i for i,line in enumerate(lines) if line.rstrip("\r\n") == IMPORT]
            if len(indices) > 1:
                return False
            if indices:
                lines.pop(indices[0])
                if not lines and entry["created"]:
                    main.unlink()
                else:
                    write(main, "".join(lines))
        sheet.unlink(missing_ok=True)
        state.pop(version, None)
        return True
    if not entry:
        if IMPORT in original.splitlines():
            return False
        entry = {"added": True, "created": not main.exists()}
        write(sheet, css)
        write(main, IMPORT + "\n" + original)
    elif IMPORT not in original.splitlines():
        return False
    elif existing != css:
        write(sheet, css)
    entry["last"] = digest(css)
    state[version] = entry
    return existing != css


def base_css(name, dark):
    """An @import of the theme you had, so Voidline's rules sit on top of it."""
    n = name.strip("'")
    adwaita = f'@import url("resource:///org/gtk/libgtk/theme/Adwaita/gtk-contained{"-dark" if dark or n.endswith("-dark") else ""}.css");'
    if not n or n in NAMES or n.lower().startswith("adwaita") or n in ("Default", "HighContrast"):
        return adwaita
    for d in (THEMES, Path.home() / ".themes", Path("/usr/share/themes")):
        for f in (["gtk-dark.css"] if dark else []) + ["gtk.css"]:
            p = d / n / "gtk-3.0" / f
            if p.is_file():
                return f'@import url("file://{p}");'
    return adwaita


def gtk3_theme(state, css, dark):
    """Returns True when the live theme carries the GTK 3 colours."""
    if not shutil.which("gsettings"):
        return False
    got = subprocess.run(["gsettings", "get", IFACE, "gtk-theme"], capture_output=True, text=True)
    if got.returncode:
        return False
    current = got.stdout.strip()
    ours = current.strip("'") in NAMES
    entry = state.get("theme3")
    folder = THEMES / NAMES[0]
    sheet, link = folder / "gtk-3.0" / "gtk.css", THEMES / NAMES[1]
    if css is None:
        if not entry:
            return False
        if ours:
            subprocess.run(["gsettings", "set", IFACE, "gtk-theme", entry["old"]])
        if read(sheet).startswith(MARKER):
            shutil.rmtree(folder, ignore_errors=True)
            if link.is_symlink():
                link.unlink()
        state.pop("theme3", None)
        return False
    if entry and not ours:
        state.pop("theme3")              # another theme was chosen since: leave it
        return False
    if any(p.is_symlink() for p in (THEMES, folder)) or (sheet.exists() and not read(sheet).startswith(MARKER)):
        return False
    old = entry["old"] if entry else current
    text = MARKER + "\n" + base_css(old, dark) + "\n" + css
    changed = read(sheet) != text
    if changed:
        write(sheet, text)
        write(folder / "index.theme", "[Desktop Entry]\nType=X-GNOME-Metatheme\nName=Voidline\n"
              "Comment=Voidline's colours on GTK 3 (Settings > Apps & startup)\n\n[X-GNOME-Metatheme]\nGtkTheme=Voidline\n")
    if not link.is_symlink():
        if link.exists():
            return False
        link.symlink_to(NAMES[0])
    if changed or not ours:
        new = NAMES[1] if current.strip("'") == NAMES[0] else NAMES[0]
        subprocess.run(["gsettings", "set", IFACE, "gtk-theme", new], check=True)
        state["theme3"] = {"old": old, "last": new}
    return True


def apply(mode, colours, modern, gtk4, gtk3):
    STATE.parent.mkdir(parents=True, exist_ok=True)
    with open(STATE.with_suffix(".lock"), "a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        backup()
        state = json.loads(read(STATE) or "{}")
        value = None if mode == "off" else mode == "dark"
        changed = False
        try:
            scheme(state, value)
            changed = settings(state, value)
            live = gtk3_theme(state, gtk3 if colours == "on" else None, mode == "dark")
            for version, payload in [("gtk-3.0", gtk3), ("gtk-4.0", gtk4)]:
                enabled = colours == "on" and (version == "gtk-3.0" or modern == "on")
                if version == "gtk-3.0" and live:
                    enabled = False          # the theme carries them; a stale copy would win
                updated = stylesheet(state, version, payload if enabled else None, payload)
                changed |= updated and version == "gtk-3.0"
        finally:
            write(STATE, json.dumps(state))
        if changed and shutil.which("systemctl"):
            subprocess.run(["systemctl", "--user", "try-restart", "xdg-desktop-portal-gtk.service"])


if __name__ == "__main__":
    if sys.argv[1:] == ["--backup"]:
        backup()
    else:
        apply(*sys.argv[1:])
