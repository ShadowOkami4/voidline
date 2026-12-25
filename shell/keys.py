#!/usr/bin/env python3
"""API keys the user gives Voidline (Steam Web API, SteamGridDB).

    keys.py has NAME        prints "yes" or "no"
    keys.py set NAME        reads the key from stdin and keeps it
    keys.py forget NAME

Kept in the Secret Service (gnome-keyring, KWallet) through secret-tool.
Without one, in ~/.local/state/voidline/keys.json, readable by you only.
Other scripts read a key with get(NAME); it is never printed by this tool,
so the shell never holds it.
"""
import json
import os
import shutil
import subprocess
import sys

NAMES = {"steam-web-api": "Steam Web API key", "steamgriddb": "SteamGridDB API key"}
STATE = os.path.join(os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state"), "voidline")
FILE = os.path.join(STATE, "keys.json")


def _tool():
    return shutil.which("secret-tool")


def _attrs(name):
    return ["service", "voidline", "account", name]


def _file_read():
    try:
        with open(FILE) as f:
            return json.load(f)
    except Exception:
        return {}


def _file_write(data):
    os.makedirs(STATE, exist_ok=True)
    fd = os.open(FILE, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w") as f:
        json.dump(data, f)


def get(name):
    tool = _tool()
    if tool:
        try:
            r = subprocess.run([tool, "lookup", *_attrs(name)], capture_output=True, text=True, timeout=10)
            if r.returncode == 0 and r.stdout.strip():
                return r.stdout.strip()
        except Exception:
            pass
    return _file_read().get(name, "")


def set_key(name, value):
    value = value.strip()
    tool = _tool()
    if tool:
        try:
            r = subprocess.run([tool, "store", "--label", "Voidline: " + NAMES.get(name, name), *_attrs(name)],
                               input=value, capture_output=True, text=True, timeout=20)
            if r.returncode == 0:
                data = _file_read()
                if name in data:
                    del data[name]
                    _file_write(data)
                return True
        except Exception:
            pass
    data = _file_read()
    data[name] = value
    _file_write(data)
    return True


def forget(name):
    tool = _tool()
    if tool:
        subprocess.run([tool, "clear", *_attrs(name)], capture_output=True, timeout=10)
    data = _file_read()
    if name in data:
        del data[name]
        _file_write(data)


def main():
    if len(sys.argv) < 3 or sys.argv[2] not in NAMES:
        print("usage: keys.py has|set|forget " + "|".join(NAMES), file=sys.stderr)
        return 2
    cmd, name = sys.argv[1], sys.argv[2]
    if cmd == "has":
        print("yes" if get(name) else "no")
    elif cmd == "set":
        value = sys.stdin.read()
        if not value.strip():
            return 1
        set_key(name, value)
        print("yes")
    elif cmd == "forget":
        forget(name)
        print("no")
    else:
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
