"""Write Voidline's terminal colours for Ghostty (and yazi) and ask open
Ghostty windows to reload.

terminal-theme.py on|off THEME [YAZI_FLAVOR]

on:  writes ~/.config/ghostty/themes/voidline and, unless the config already
     names a theme of its own, adds one marked line `theme = voidline`.
off: takes that marked line out again; the theme file stays, unused.
yazi: the flavor goes to ~/.config/yazi/flavors/voidline.yazi/flavor.toml;
     a theme.toml naming it is written only where there is none (or it is
     still Voidline's own). off removes only Voidline's own theme.toml.
Only lines and files Voidline wrote are ever touched.
"""
import os
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config") / "ghostty"
THEME = ROOT / "themes" / "voidline"
MARK = "# Voidline: terminal colours (Settings > Apps & startup)"
LINE = "theme = voidline"
YAZI = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config") / "yazi"
YAZI_MARK = "# Written by Voidline: use its flavor. Replace this file to choose your own."
YAZI_THEME = YAZI_MARK + '\n[flavor]\ndark = "voidline"\nlight = "voidline"\n'


def write(path, text):
    if path.is_symlink() or path.parent.is_symlink():
        raise SystemExit(f"refusing symlink {path}")
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as tmp:
        tmp.write(text.encode())
    try:
        if path.exists():
            os.chmod(tmp.name, path.stat().st_mode & 0o777)
        os.replace(tmp.name, path)
    finally:
        Path(tmp.name).unlink(missing_ok=True)


def config():
    # Ghostty 1.2+ reads config.ghostty; older ones `config`.
    for name in ("config.ghostty", "config"):
        if (ROOT / name).is_file():
            return ROOT / name
    return ROOT / "config.ghostty"


def yazi(mode, flavor):
    theme = YAZI / "theme.toml"
    ours = theme.is_file() and theme.read_text() == YAZI_THEME
    if mode == "on":
        target = YAZI / "flavors" / "voidline.yazi" / "flavor.toml"
        if not target.exists() or target.read_text() != flavor:
            write(target, flavor)
        if not theme.exists():
            write(theme, YAZI_THEME)
    elif ours:
        theme.unlink()


def main(mode, theme, flavor=None):
    cfg = config()
    text = cfg.read_text() if cfg.exists() else ""
    lines = text.splitlines()
    ours = [i for i, l in enumerate(lines) if l.strip() == MARK]
    cleaned = [l for i, l in enumerate(lines) if i not in ours and not (i - 1 in ours and l.strip() == LINE)]
    changed = False
    if mode == "on":
        if not THEME.exists() or THEME.read_text() != theme:
            write(THEME, theme)
            changed = True
        own = any(l.split("=")[0].strip() == "theme" for l in cleaned if not l.lstrip().startswith("#") and "=" in l)
        want = cleaned if own else cleaned + [MARK, LINE]
    else:
        want = cleaned
    new = "\n".join(want).rstrip("\n") + "\n" if want else ""
    if new != (text if text.endswith("\n") or not text else text + "\n"):
        write(cfg, new)
        changed = True
    if flavor is not None:
        yazi(mode, flavor)
    if changed:
        # Ghostty reloads its config on SIGUSR2; only this user's windows.
        subprocess.run(["pkill", "-USR2", "-u", str(os.getuid()), "-x", "ghostty"], check=False)


if __name__ == "__main__":
    if len(sys.argv) not in (3, 4) or sys.argv[1] not in ("on", "off"):
        raise SystemExit(__doc__)
    main(*sys.argv[1:])
