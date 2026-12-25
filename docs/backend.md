# voidlined, the background service

`voidlined` (in `daemon/`) is a small Rust service the shell talks to over
one Unix socket. It does what used to take a separate program each:

| Topic | Instead of | Source |
|---|---|---|
| System load (processor, memory, heat, uptime) | a Python reader | `/proc`, `/sys/class/thermal` |
| Network state (running, Wi-Fi on, connection in use) | `nmcli monitor` + `nmcli` queries | NetworkManager over D-Bus |
| Drives plugged in or out | `udisksctl monitor` | UDisks2 over D-Bus |
| Tablets and Stream Decks plugged in or out | two `udevadm monitor` | kernel uevents (netlink) |
| About to sleep, asked to lock | two `dbus-monitor` | logind over D-Bus |
| The Steam library (game screen, launcher) | a shell scan with `sed` and `find` per game (about 0.9 s) | appmanifests, about 10 ms |
| Steam's grid art | `gridart.py grid` | the grid folder |
| Wallpaper Engine backgrounds | `wallpaper-engine.py` | project.json of every background |
| Bluetooth pairing questions | `bluetoothctl --agent` | its own BlueZ agent (org.bluez.Agent1) |
| Live audio bars (media widget) | `cava` | the default output's monitor through PipeWire's Pulse server, FFT |
| Brightness of monitors on a cable | `ddcutil` for every reading and every slider step | DDC/CI on the graphics card's I2C buses |
| VPN connections | `nmcli` every 4 s while quick settings are open | NetworkManager over D-Bus |
| Plugged-in drives | `lsblk` after each change | UDisks2 over D-Bus |
| A PC's draw and heat (Power & lock) | `nvidia-smi` every 2 s | NVML (loaded only while asked) or amdgpu hwmon |
| QR codes for sharing Wi-Fi | `qrencode` (optional) | its own encoder |

It uses about 8 MB (some 14 MB once the Power page has asked the graphics
card), the programs it replaces about 70 MB together. It never
polls: system load is read only while something in the shell shows it, as
often as the fastest view asks (down to 100 ms), and everything else waits
for events. The folders the scans found are watched (inotify): a game
installed or removed, new grid art or a downloaded background shows up on
its own, a few seconds after Steam is done writing.

## Optional by design

The shell works without it. `shell/services/Backend.qml` looks for the
socket; while it is not there the services start their own programs, as
before. When it answers they hand over, and if it goes away they take over
again within a few seconds. `VOIDLINE_NO_DAEMON=1` in the shell's
environment leaves it unused.

## Installing

`install.sh` builds it with cargo (when Rust is installed) to
`~/.local/bin/voidlined` and installs `voidlined.socket` and
`voidlined.service` to `~/.config/systemd/user`. systemd opens the socket
and starts the service when the shell first connects. The package ships it
in `/usr/bin` with the units in `/usr/lib/systemd/user`; `voidline-setup`
enables the socket. `install.sh --uninstall` removes it.

    systemctl --user status voidlined.socket voidlined.service
    journalctl --user -u voidlined

## Protocol

The socket is `$XDG_RUNTIME_DIR/voidline/voidlined.sock` (mode 0600). One JSON
object per line, both ways.

From the service:

    {"topic":"hello","version":"0.4.2"}
    {"topic":"network","available":true,"wifiEnabled":true,"type":"ethernet","name":"Wired connection 1"}
    {"topic":"sys","cpu":0.02,"mt":32584996,"ma":27714392,"t":46,"up":2077}
    {"topic":"drives"}
    {"topic":"udev","subsystem":"hid","action":"add"}
    {"topic":"login","event":"sleep"}
    {"topic":"changed","what":"steam"}          steam, grid or engine: ask again
    {"topic":"reply","id":7,"data":…}            the answer to request 7
    {"topic":"vpn","list":[{"name":"Work","active":false}]}
    {"topic":"bt","ready":true}                    the pairing agent is registered
    {"topic":"bt","ask":{"kind":"confirm","code":"123456","device":"/org/bluez/hci0/dev_…"}}
    {"topic":"bt","cancel":true}                   BlueZ took the question back
    {"topic":"bars","v":[…32 numbers 0..1000…]}   60 a second, only to clients that asked
    {"topic":"power","ct":48,"gpu":{"name":"…","w":24.2,"cap":220,"t":41,"load":37}}

`hello` and the latest `network` come on connecting. `cpu` is 0–1 (`null`
on the first reading), memory in kB, `t` in °C (0 when unknown), `up` in
seconds. `type` is `wifi`, `ethernet` or empty, as `nmcli` would say.

To the service:

    {"sys":500}     system load every 500 ms (at least 100); 0 to stop
    {"req":"steam","id":7}    scan: steam, grid, engine, drives or displays
    {"bt":true}               be the pairing agent (while Bluetooth is on)
    {"btAnswer":"yes"}        yes, no, or the code typed
    {"bars":true}             send the audio bars (while they are shown and music plays)
    {"ddc":{"bus":7,"value":40}}   set a monitor's brightness (its own scale)
    {"power":2000}            processor heat and the graphics card's draw every 2 s; 0 to stop
    {"req":"qr","text":"WIFI:…","ec":"H","id":8}   a QR code: {"size":33,"dark":"0110…"}, row by row; ec L, M (default), Q or H

`data` is what the shell's own scans print: for `steam` one row per game,
`[id, name, size, last played, poster, hero, logo, folder]`; for `grid`
the output of `gridart.py grid`; for `engine` that of `wallpaper-engine.py`.
`drives` lists file systems on partitions and disks with `rm` (removable
or on USB), as `lsblk` did; `displays` lists the monitors that answer over
the cable, `[{bus, mfg, model, serial, max, now}]`, which the shell matches
to its screens by serial or model. The shell gives up on an answer after
ten seconds and scans itself.

`power`: `ct` is the processor package in °C (0 when unknown); `gpu` is
null without an NVIDIA or AMD card, `w` its draw in W (null when the card
does not report it), `cap` its power limit. NVML is opened only while some
client asks and closed when nobody does; on laptops the shell does not ask
(it would wake a sleeping graphics card). The text of a QR request is
neither kept nor logged.

The pairing agent is registered with BlueZ only while a shell wants it, as
the default agent; several shells share it, the first answer counts.
Monitor brightness needs access to `/dev/i2c-*`, which ddcutil's udev rule
gives the logged-in user (or the `i2c` group). The audio bars need
PipeWire's Pulse server (`pipewire-pulse`); without it the shell uses cava.

Each client asks for its own rate; the service follows the fastest and
stops reading when nobody asks. Several shells (a test instance next to the
running one) can connect at the same time.

## Not in it (yet)

The audio filters stay their own programs: they are PipeWire itself. The
clipboard watcher (`wl-paste`) needs Wayland, which the service does not
talk to. Searching
and subscribing in the Workshop and SteamGridDB stay in Python on purpose:
they use your API keys, and a service that runs all the time should not
hold them. Preparing scenes and assets for linux-wallpaperengine stays
there too; it runs once per background.
