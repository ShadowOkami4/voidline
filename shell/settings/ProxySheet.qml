import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.m3 as M3
import qs.widgets

// The proxy for this account: the desktop's own setting (org.gnome.system
// .proxy, which browsers and GTK and Qt apps follow at once) and, by hand,
// http_proxy and friends for terminal programs in a file of Voidline's own
// (~/.config/environment.d/90-voidline-proxy.conf, read at login, removed
// again when the proxy is off). Nothing outside these is changed.
Sheet {
    id: ps
    property bool shownNow: false
    property bool loading: false
    property string note: ""
    property bool noteOk: false
    property bool busy: false
    property var cur: ({ mode: "none" })

    property string dMode: "none"
    property string dUrl: ""
    property string dHttp: ""
    property string dHttps: ""
    property bool dSame: true
    property string dSocks: ""
    property string dSkip: ""

    // Shown on the Network page.
    readonly property string summary: cur.mode === "manual" ? (cur.http || cur.socks || Lang.t("By hand"))
        : cur.mode === "auto" ? Lang.t("Automatic") : Lang.t("Off")
    readonly property bool available: !!cur.ok

    open: shownNow
    icon: "public"; accent: 0; lobes: 0
    title: Lang.t("Proxy")
    subtitle: Lang.t("For this account: browsers and apps at once, terminal programs after the next login.")
    onClosing: shownNow = false

    function show() { note = ""; shownNow = true; read() }
    function read() { loading = true; reader.running = true }
    Component.onCompleted: read()

    readonly property string envFile: Quickshell.env("HOME") + "/.config/environment.d/90-voidline-proxy.conf"
    Process {
        id: reader
        command: ["sh", "-c", `command -v gsettings >/dev/null || exit 3
g() { gsettings get "$1" "$2" 2>/dev/null; }
echo "mode=$(g org.gnome.system.proxy mode)"
echo "url=$(g org.gnome.system.proxy autoconfig-url)"
echo "skip=$(g org.gnome.system.proxy ignore-hosts)"
for s in http https socks; do echo "$s.host=$(g org.gnome.system.proxy.$s host)"; echo "$s.port=$(g org.gnome.system.proxy.$s port)"; done`]
        stdout: StdioCollector { id: readOut }
        onExited: code => {
            ps.loading = false
            if (code !== 0) { ps.cur = { mode: "none", ok: false }; return }
            const raw = {}
            for (const line of readOut.text.split("\n")) {
                const i = line.indexOf("=")
                if (i > 0) raw[line.slice(0, i)] = line.slice(i + 1).trim()
            }
            const str = v => (v || "").replace(/^'(.*)'$/, "$1")
            const hp = s => { const h = str(raw[s + ".host"]), p = parseInt(raw[s + ".port"]) || 0; return h ? h + (p ? ":" + p : "") : "" }
            const skip = []
            const re = /'([^']*)'/g
            let m
            while ((m = re.exec(raw.skip || "")) !== null) skip.push(m[1])
            ps.cur = { ok: true, mode: str(raw.mode) || "none", url: str(raw.url), http: hp("http"), https: hp("https"), socks: hp("socks"), skip: skip.join(", ") }
            ps.reset()
        }
    }
    function reset() {
        dMode = cur.mode; dUrl = cur.url || ""; dHttp = cur.http || ""; dHttps = cur.https || ""
        dSame = !cur.https || cur.https === cur.http
        dSocks = cur.socks || ""; dSkip = cur.skip || "localhost, 127.0.0.0/8, ::1"
        urlField.text = dUrl; httpField.text = dHttp; httpsField.text = dHttps; socksField.text = dSocks; skipField.text = dSkip
    }

    // host:port, port 1–65535; empty is allowed where it is optional.
    function hostPort(s) {
        const t = s.trim().replace(/^[a-z0-9]+:\/\//i, "").replace(/\/$/, "")
        const m = t.match(/^(\[[0-9a-fA-F:]+\]|[A-Za-z0-9._-]+):(\d{1,5})$/)
        return m && +m[2] >= 1 && +m[2] <= 65535 ? { host: m[1], port: +m[2] } : null
    }
    readonly property bool httpBad: dMode === "manual" && !hostPort(dHttp) && !(dHttp.trim() === "" && dSocks.trim() !== "")
    readonly property bool httpsBad: dMode === "manual" && !dSame && dHttps.trim() !== "" && !hostPort(dHttps)
    readonly property bool socksBad: dMode === "manual" && dSocks.trim() !== "" && !hostPort(dSocks)
    readonly property bool urlBad: dMode === "auto" && !/^(https?|file):\/\/\S+$/.test(dUrl.trim())
    readonly property bool valid: !httpBad && !httpsBad && !socksBad && !urlBad
    readonly property bool dirty: dMode !== cur.mode
        || (dMode === "auto" && dUrl.trim() !== (cur.url || ""))
        || (dMode === "manual" && (dHttp.trim() !== (cur.http || "") || (dSame ? dHttp.trim() : dHttps.trim()) !== (cur.https || "")
            || dSocks.trim() !== (cur.socks || "") || dSkip.trim() !== (cur.skip || "")))

    function save() {
        if (!dirty || !valid || busy) return
        busy = true; note = ""
        const h = hostPort(dHttp) || { host: "", port: 0 }
        const s = (dSame ? hostPort(dHttp) : hostPort(dHttps)) || { host: "", port: 0 }
        const k = hostPort(dSocks) || { host: "", port: 0 }
        const skip = dSkip.split(/[\s,]+/).filter(x => x.length > 0).map(x => x.replace(/['\\]/g, ""))
        const variant = "[" + skip.map(x => "'" + x + "'").join(", ") + "]"
        writer.command = ["sh", "-c", `
mode="$1"; url="$2"; hh="$3"; hp="$4"; sh_="$5"; sp="$6"; kh="$7"; kp="$8"; skip="$9"; noproxy="\${10}"; file="\${11}"
P=org.gnome.system.proxy
gsettings set $P mode "$mode" || exit 1
if [ "$mode" = auto ]; then gsettings set $P autoconfig-url "$url"; fi
if [ "$mode" = manual ]; then
  gsettings set $P.http host "$hh"; gsettings set $P.http port "$hp"
  gsettings set $P.https host "$sh_"; gsettings set $P.https port "$sp"
  gsettings set $P.socks host "$kh"; gsettings set $P.socks port "$kp"
  gsettings set $P ignore-hosts "$skip"
fi
# The file for terminal programs: only Voidline's own.
mark="# Written by Voidline (Settings > Network > Proxy)."
if [ -e "$file" ] && ! head -1 "$file" | grep -qF "$mark"; then echo "keep" >&2; exit 0; fi
names="http_proxy HTTP_PROXY https_proxy HTTPS_PROXY all_proxy ALL_PROXY no_proxy NO_PROXY"
if [ "$mode" = manual ]; then
  mkdir -p "$(dirname "$file")"
  {
    echo "$mark"
    [ -n "$hh" ] && echo "http_proxy=http://$hh:$hp/" && echo "HTTP_PROXY=http://$hh:$hp/"
    [ -n "$sh_" ] && echo "https_proxy=http://$sh_:$sp/" && echo "HTTPS_PROXY=http://$sh_:$sp/"
    [ -n "$kh" ] && echo "all_proxy=socks5://$kh:$kp/" && echo "ALL_PROXY=socks5://$kh:$kp/"
    echo "no_proxy=$noproxy"; echo "NO_PROXY=$noproxy"
  } > "$file"
  grep -v '^#' "$file" | xargs -r systemctl --user set-environment >/dev/null 2>&1 || :
else
  rm -f "$file"
  systemctl --user unset-environment $names >/dev/null 2>&1 || :
fi
exit 0`, "sh", dMode, dUrl.trim(), h.host, String(h.port), s.host, String(s.port), k.host, String(k.port), variant, skip.join(","), envFile]
        writer.running = true
    }
    Process {
        id: writer
        stderr: StdioCollector { id: writeErr }
        onExited: code => {
            ps.busy = false
            ps.noteOk = code === 0
            if (code !== 0) { ps.note = writeErr.text.trim().split("\n").pop() || Lang.t("That did not work."); return }
            ps.note = writeErr.text.includes("keep")
                ? Lang.t("Saved for apps. The file for terminal programs is not Voidline's, so it was left alone.")
                : Lang.t("Saved.")
            ps.read()
        }
    }

    component Label: M3.Txt { role: "titleSmall"; color: M3.Md.primary; leftPadding: 4 }

    M3.Txt {
        visible: !ps.loading && !ps.available
        width: parent.width; wrapMode: Text.WordWrap; role: "bodyMedium"; color: M3.Md.error
        text: Lang.t("The desktop's proxy setting is missing. Install gsettings-desktop-schemas.")
    }
    M3.Segmented {
        visible: ps.available
        width: parent.width; fill: true
        value: ps.dMode
        options: [{ id: "none", label: Lang.t("Off") }, { id: "auto", label: Lang.t("Automatic") }, { id: "manual", label: Lang.t("By hand") }]
        onPicked: id => ps.dMode = id
    }
    Column {
        visible: ps.available && ps.dMode === "auto"
        width: parent.width
        spacing: 8
        Label { text: Lang.t("Configuration address") }
        SettingsField { id: urlField; width: parent.width; icon: "link"; hint: "http://wpad.example/proxy.pac"; onTextChanged: ps.dUrl = text; onAccepted: ps.save() }
        M3.Txt { visible: ps.urlBad && ps.dUrl.length > 0; leftPadding: 4; role: "bodySmall"; color: M3.Md.error; text: Lang.t("An address starting with http://, https:// or file://.") }
    }
    Column {
        visible: ps.available && ps.dMode === "manual"
        width: parent.width
        spacing: 8
        Label { text: "HTTP" }
        SettingsField { id: httpField; width: parent.width; icon: "public"; hint: "proxy.example:3128"; onTextChanged: ps.dHttp = text }
        M3.ListGroup {
            width: parent.width
            M3.ListItem { icon: "https"; accent: 2; lobes: 5; headline: Lang.t("Same proxy for HTTPS"); toggle: true; checked: ps.dSame; onClicked: ps.dSame = !ps.dSame }
        }
        SettingsField { id: httpsField; visible: !ps.dSame; width: parent.width; icon: "https"; hint: Lang.t("HTTPS proxy, e.g. proxy.example:3128"); onTextChanged: ps.dHttps = text }
        Label { text: Lang.t("SOCKS (optional)") }
        SettingsField { id: socksField; width: parent.width; icon: "hub"; hint: "socks.example:1080"; onTextChanged: ps.dSocks = text }
        Label { text: Lang.t("Not through the proxy") }
        SettingsField { id: skipField; width: parent.width; icon: "block"; hint: "localhost, 127.0.0.0/8, ::1, .intranet"; onTextChanged: ps.dSkip = text }
        M3.Txt { visible: ps.httpBad || ps.httpsBad || ps.socksBad; width: parent.width; leftPadding: 4; role: "bodySmall"; color: M3.Md.error; wrapMode: Text.WordWrap
            text: Lang.t("Write each proxy as name:port, like proxy.example:3128.") }
    }
    M3.Txt {
        visible: ps.note !== ""
        width: parent.width; leftPadding: 4; wrapMode: Text.WordWrap; role: "bodyMedium"
        color: ps.noteOk ? M3.Md.primary : M3.Md.error
        text: ps.note
    }
    actions: [
        M3.Button { variant: "text"; text: Lang.t("Close"); onClicked: ps.shownNow = false },
        M3.Button { text: ps.busy ? Lang.t("Saving…") : Lang.t("Save"); enabled: ps.dirty && ps.valid && !ps.busy; onClicked: ps.save() }
    ]
}
