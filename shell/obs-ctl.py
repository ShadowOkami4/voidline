#!/usr/bin/env python3
"""OBS for Voidline's recording widget, through OBS's own WebSocket server
(obs-websocket 5, built into OBS 28 and later; Tools > WebSocket Server
Settings > Enable WebSocket server).

    obs-ctl.py status        one JSON line: { ok, recording, seconds, scene, scenes }
    obs-ctl.py toggle        starts or stops recording
    obs-ctl.py scene NAME    switches the scene

Port and password are read from OBS's settings on this computer at the
moment of the call (plugin_config/obs-websocket/config.json); they are not
kept anywhere. Prints { "ok": false, "why": ... } when OBS is not running or
its server is off. Standard library only.
"""
import base64
import hashlib
import json
import os
import socket
import struct
import sys


def settings():
    base = os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config")
    for p in (os.path.join(base, "obs-studio/plugin_config/obs-websocket/config.json"),
              os.path.expanduser("~/.var/app/com.obsproject.Studio/config/obs-studio/plugin_config/obs-websocket/config.json")):
        try:
            with open(p) as f:
                c = json.load(f)
            return c.get("server_port", 4455), c.get("server_password", "") if c.get("auth_required", True) else "", c.get("server_enabled", False)
        except (OSError, ValueError):
            continue
    return 4455, "", None


class Ws:
    def __init__(self, port):
        self.s = socket.create_connection(("127.0.0.1", port), timeout=3)
        key = base64.b64encode(os.urandom(16)).decode()
        self.s.sendall((f"GET / HTTP/1.1\r\nHost: 127.0.0.1:{port}\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n"
                        f"Sec-WebSocket-Key: {key}\r\nSec-WebSocket-Version: 13\r\n"
                        "Sec-WebSocket-Protocol: obswebsocket.json\r\n\r\n").encode())
        head = b""
        while b"\r\n\r\n" not in head:
            chunk = self.s.recv(1024)
            if not chunk:
                raise OSError("closed")
            head += chunk
        if b" 101 " not in head.split(b"\r\n")[0]:
            raise OSError("no websocket")
        self.buf = head.split(b"\r\n\r\n", 1)[1]

    def _read(self, n):
        while len(self.buf) < n:
            chunk = self.s.recv(4096)
            if not chunk:
                raise OSError("closed")
            self.buf += chunk
        out, self.buf = self.buf[:n], self.buf[n:]
        return out

    def send(self, obj):
        data = json.dumps(obj).encode()
        mask = os.urandom(4)
        n = len(data)
        head = bytes([0x81]) + (bytes([0x80 | n]) if n < 126 else bytes([0x80 | 126]) + struct.pack(">H", n) if n < 65536
                                 else bytes([0x80 | 127]) + struct.pack(">Q", n))
        self.s.sendall(head + mask + bytes(b ^ mask[i % 4] for i, b in enumerate(data)))

    def recv(self):
        while True:
            b0, b1 = self._read(2)
            n = b1 & 0x7F
            if n == 126:
                n = struct.unpack(">H", self._read(2))[0]
            elif n == 127:
                n = struct.unpack(">Q", self._read(8))[0]
            payload = self._read(n)
            if b0 & 0x0F == 1:
                return json.loads(payload)
            if b0 & 0x0F == 8:
                raise OSError("closed")

    def request(self, kind, data=None):
        self.send({"op": 6, "d": {"requestType": kind, "requestId": kind, "requestData": data or {}}})
        while True:
            m = self.recv()
            if m.get("op") == 7 and m["d"].get("requestId") == kind:
                return m["d"].get("responseData") or {}


def connect():
    port, password, enabled = settings()
    ws = Ws(port)
    hello = ws.recv()["d"]
    ident = {"rpcVersion": 1, "eventSubscriptions": 0}
    auth = hello.get("authentication")
    if auth:
        secret = base64.b64encode(hashlib.sha256((password + auth["salt"]).encode()).digest()).decode()
        ident["authentication"] = base64.b64encode(hashlib.sha256((secret + auth["challenge"]).encode()).digest()).decode()
    ws.send({"op": 1, "d": ident})
    if ws.recv().get("op") != 2:
        raise OSError("refused")
    return ws


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else "status"
    try:
        ws = connect()
    except (OSError, ValueError, KeyError) as e:
        installed = any(os.access(os.path.join(p, "obs"), os.X_OK) for p in os.environ.get("PATH", "").split(":"))
        print(json.dumps({"ok": False, "installed": installed, "why": str(e)}))
        return
    if cmd == "toggle":
        ws.request("ToggleRecord")
    elif cmd == "scene" and len(sys.argv) > 2:
        ws.request("SetCurrentProgramScene", {"sceneName": sys.argv[2]})
    rec = ws.request("GetRecordStatus")
    scenes = ws.request("GetSceneList")
    print(json.dumps({"ok": True, "installed": True, "recording": bool(rec.get("outputActive")),
                      "seconds": int((rec.get("outputDuration") or 0) / 1000),
                      "scene": scenes.get("currentProgramSceneName", ""),
                      "scenes": [s.get("sceneName", "") for s in reversed(scenes.get("scenes", []))]}))


if __name__ == "__main__":
    main()
