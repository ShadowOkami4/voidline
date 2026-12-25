import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.m3 as M3
import qs.widgets

// One saved connection (Wi-Fi or cable) in detail, through nmcli: what it
// has right now (addresses, router, DNS, hardware address, band), its
// password (read only when you ask to see it), connecting by itself,
// metered, the private hardware address, IP and DNS by hand, forgetting.
// Changes go to NetworkManager with "nmcli connection modify"; a new
// password goes in on nmcli's input, never on a command line. A connection
// in use reconnects for a moment to take them.
Sheet {
    id: cs
    // Open with showSsid(name), showDevice(dev) or showUuid(uuid).
    property string uuid: ""
    property var c: ({})            // the saved settings
    property var now: ({})          // what the device has now (empty: not in use)
    property bool loading: false
    property string note: ""
    property bool busy: false
    readonly property bool wifi: c["connection.type"] === "802-11-wireless"
    readonly property bool secured: wifi && !!c["802-11-wireless-security.key-mgmt"] && c["802-11-wireless-security.key-mgmt"] !== "none"
    readonly property bool active: !!now.dev

    // The draft.
    property bool dAuto: true
    property bool dMetered: false
    property string dMac: ""
    property string dMethod: "auto"
    property string dAddr: ""
    property string dGw: ""
    property bool dDnsOwn: false
    property string dDns: ""
    property string dPass: ""
    // The password, only after "show".
    property string psk: ""
    property bool shown: false
    property bool forgetAsk: false

    open: uuid !== "" || loading
    icon: wifi ? "wifi" : "lan"
    accent: wifi ? 0 : 4
    lobes: wifi ? 8 : 6
    title: wifi ? (c["802-11-wireless.ssid"] || c["connection.id"] || "") : (c["connection.id"] || Lang.t("Cable"))
    subtitle: loading ? Lang.t("Reading…")
        : active ? [Lang.t("Connected"), now.band, now.rate].filter(x => !!x).join("  ·  ")
        : Lang.t("Saved, not connected")
    onClosing: close()

    function showSsid(ssid) { load(["ssid", ssid]) }
    function showDevice(dev) { load(["dev", dev]) }
    function showUuid(u) { load(["uuid", u]) }
    function load(args) {
        note = ""; psk = ""; shown = false; forgetAsk = false; dPass = ""
        loading = true
        reader.command = ["sh", "-c", readScript, "sh"].concat(args)
        reader.running = true
    }
    function close() {
        uuid = ""; loading = false; psk = ""; shown = false; dPass = ""; passField.text = ""; note = ""; forgetAsk = false
    }

    readonly property string readScript: `
case "$1" in
  uuid) u="$2" ;;
  dev) u=$(nmcli -t -f DEVICE,UUID connection show --active | awk -F: -v d="$2" '$1==d{print $2; exit}') ;;
  ssid) u=""
    for c in $(nmcli -t -f UUID,TYPE connection show | sed -n 's/:802-11-wireless$//p'); do
      [ "$(nmcli -e no -g 802-11-wireless.ssid connection show "$c")" = "$2" ] || continue
      [ "$(nmcli -e no -g 802-11-wireless.mode connection show "$c")" = ap ] && continue
      u=$c; nmcli -t -f UUID connection show --active | grep -qx "$c" && break
    done ;;
esac
[ -n "$u" ] || exit 1
echo "uuid:$u"
nmcli -e no -t -f connection.id,connection.type,connection.autoconnect,connection.metered,802-11-wireless.ssid,802-11-wireless.cloned-mac-address,802-11-wireless-security.key-mgmt,ipv4.method,ipv4.addresses,ipv4.gateway,ipv4.dns,ipv4.ignore-auto-dns,ipv6.dns,GENERAL.DEVICES connection show "$u"
d=$(nmcli -e no -g GENERAL.DEVICES connection show "$u")
if [ -n "$d" ]; then
  echo "now.dev:$d"
  nmcli -e no -t -f GENERAL.HWADDR,IP4.ADDRESS,IP4.GATEWAY,IP4.DNS,IP6.ADDRESS,IP6.DNS device show "$d" | sed 's/^/now./'
  nmcli -e no -t -f IN-USE,FREQ,RATE dev wifi list ifname "$d" --rescan no 2>/dev/null | sed -n 's/^\\*:/now.wifi:/p'
fi`
    Process {
        id: reader
        stdout: StdioCollector { id: readOut }
        onExited: code => {
            cs.loading = false
            if (code !== 0) { cs.uuid = ""; return }
            const c = {}, now = { ip4: [], dns: [], ip6: [] }
            for (const line of readOut.text.split("\n")) {
                const i = line.indexOf(":")
                if (i < 1) continue
                const k = line.slice(0, i), v = line.slice(i + 1).trim()
                if (k === "uuid") cs.uuid = v
                else if (k === "now.dev") now.dev = v
                else if (k === "now.GENERAL.HWADDR") now.mac = v
                else if (k.startsWith("now.IP4.ADDRESS")) now.ip4.push(v)
                else if (k === "now.IP4.GATEWAY") now.gw = v
                else if (k.startsWith("now.IP4.DNS") || k.startsWith("now.IP6.DNS")) now.dns.push(v)
                else if (k.startsWith("now.IP6.ADDRESS")) { if (!v.startsWith("fe80")) now.ip6.push(v) }
                else if (k === "now.wifi") {
                    const f = v.split(":")
                    const mhz = parseInt(f[0])
                    now.band = mhz > 5900 ? "6 GHz" : mhz > 4000 ? "5 GHz" : mhz > 0 ? "2.4 GHz" : ""
                    now.rate = (f[1] || "").replace("Mbit/s", "Mbit/s").trim()
                }
                else c[k] = v
            }
            cs.c = c
            cs.now = now
            cs.reset()
        }
    }
    // The draft from what is saved.
    function reset() {
        dAuto = c["connection.autoconnect"] !== "no"
        dMetered = c["connection.metered"] === "yes"
        dMac = c["802-11-wireless.cloned-mac-address"] || ""
        dMethod = c["ipv4.method"] === "manual" ? "manual" : "auto"
        dAddr = (c["ipv4.addresses"] || "").split(",")[0].trim()
        dGw = c["ipv4.gateway"] || ""
        dDnsOwn = c["ipv4.ignore-auto-dns"] === "yes"
        dDns = [c["ipv4.dns"], c["ipv6.dns"]].filter(x => !!x).join(", ")
        addrField.text = dAddr; gwField.text = dGw; dnsField.text = dDns
    }

    // ---- checking what was typed ----
    function isV4(s) { return /^(25[0-5]|2[0-4]\d|1?\d?\d)(\.(25[0-5]|2[0-4]\d|1?\d?\d)){3}$/.test(s) }
    function isV6(s) { return s.includes(":") && /^[0-9a-fA-F:.]+$/.test(s) }
    function addrOk(s) { const p = s.split("/"); return p.length <= 2 && isV4(p[0]) && (p.length === 1 || (/^\d+$/.test(p[1]) && +p[1] >= 1 && +p[1] <= 32)) }
    readonly property var dnsList: dDns.split(/[\s,;]+/).filter(x => x.length > 0)
    readonly property bool addrBad: dMethod === "manual" && !addrOk(dAddr.trim())
    readonly property bool gwBad: dMethod === "manual" && dGw.trim() !== "" && !isV4(dGw.trim())
    readonly property bool dnsBad: dDnsOwn && (dnsList.length === 0 || dnsList.some(x => !isV4(x) && !isV6(x)))
    readonly property bool passBad: dPass.length > 0 && (dPass.length < 8 || dPass.length > 63)
    readonly property bool valid: !addrBad && !gwBad && !dnsBad && !passBad

    // What changes, as nmcli modify pairs.
    readonly property var changes: {
        const out = []
        const put = (k, v) => out.push(k, v)
        if (dAuto !== (c["connection.autoconnect"] !== "no")) put("connection.autoconnect", dAuto ? "yes" : "no")
        if (dMetered !== (c["connection.metered"] === "yes")) put("connection.metered", dMetered ? "yes" : "unknown")
        if (wifi && dMac !== (c["802-11-wireless.cloned-mac-address"] || "")) put("802-11-wireless.cloned-mac-address", dMac)
        const wasManual = c["ipv4.method"] === "manual"
        if (dMethod === "manual") {
            const a = dAddr.trim().includes("/") ? dAddr.trim() : dAddr.trim() + "/24"
            if (!wasManual || a !== (c["ipv4.addresses"] || "") || dGw.trim() !== (c["ipv4.gateway"] || ""))
                put("ipv4.method", "manual"), put("ipv4.addresses", a), put("ipv4.gateway", dGw.trim())
        } else if (wasManual) {
            put("ipv4.method", "auto"), put("ipv4.addresses", ""), put("ipv4.gateway", "")
        }
        const v4 = dnsList.filter(x => isV4(x)).join(","), v6 = dnsList.filter(x => !isV4(x)).join(",")
        const wasOwn = c["ipv4.ignore-auto-dns"] === "yes"
        if (dDnsOwn) {
            if (!wasOwn || v4 !== (c["ipv4.dns"] || "") || v6 !== (c["ipv6.dns"] || ""))
                put("ipv4.dns", v4), put("ipv4.ignore-auto-dns", "yes"), put("ipv6.dns", v6), put("ipv6.ignore-auto-dns", v6 ? "yes" : "no")
        } else if (wasOwn || (c["ipv4.dns"] || "")) {
            put("ipv4.dns", ""), put("ipv4.ignore-auto-dns", "no"), put("ipv6.dns", ""), put("ipv6.ignore-auto-dns", "no")
        }
        return out
    }
    readonly property bool dirty: changes.length > 0 || dPass.length > 0

    function save() {
        if (!dirty || !valid || busy) return
        busy = true; note = ""
        writer.environment = { VL_SECRET: dPass }
        writer.command = ["sh", "-c", `
u="$1"; again="$2"; shift 2
if [ $# -gt 0 ]; then nmcli connection modify uuid "$u" "$@" || exit 1; fi
if [ -n "$VL_SECRET" ]; then
  printf 'set 802-11-wireless-security.psk %s\\nsave\\nquit\\n' "$VL_SECRET" | nmcli connection edit uuid "$u" >/dev/null || exit 1
fi
[ "$again" = 1 ] && nmcli --wait 25 connection up uuid "$u" >/dev/null
exit 0`, "sh", uuid, active ? "1" : "0"].concat(changes)
        writer.running = true
        dPass = ""; passField.text = ""
    }
    Process {
        id: writer
        stderr: StdioCollector { id: writeErr }
        onExited: code => {
            writer.environment = ({})
            cs.busy = false
            if (code === 0) { cs.note = Lang.t("Saved."); cs.showUuid(cs.uuid) }
            else cs.note = writeErr.text.trim().split("\n").pop() || Lang.t("That did not work.")
        }
    }
    function forget() {
        if (!forgetAsk) { forgetAsk = true; return }
        gone.command = ["nmcli", "connection", "delete", "uuid", uuid]
        gone.running = true
    }
    Process { id: gone; onExited: code => { if (code === 0) cs.close(); else cs.note = Lang.t("That did not work.") } }

    // The password: read when asked, dropped when the sheet closes.
    function reveal() {
        if (shown) { shown = false; psk = ""; return }
        secret.command = ["nmcli", "-e", "no", "-s", "-g", "802-11-wireless-security.psk", "connection", "show", "uuid", uuid]
        secret.running = true
    }
    Process {
        id: secret
        stdout: StdioCollector { id: secretOut }
        onExited: code => {
            cs.psk = code === 0 ? secretOut.text.replace(/\n$/, "") : ""
            cs.shown = code === 0
            if (code !== 0) cs.note = Lang.t("The password could not be read.")
        }
    }

    // ---- what it shows ----
    component Label: M3.Txt { role: "titleSmall"; color: M3.Md.primary; leftPadding: 4 }

    // Right now.
    M3.ListGroup {
        visible: cs.active
        width: parent.width
        title: Lang.t("Right now")
        M3.ListItem { interactive: false; icon: "lan"; accent: 0; lobes: 8; headline: Lang.t("Address"); value: (cs.now.ip4 || []).join(", ") }
        M3.ListItem { visible: (cs.now.ip6 || []).length > 0; interactive: false; icon: "language"; accent: 1; lobes: 5; headline: "IPv6"; supporting: (cs.now.ip6 || []).join("\n") }
        M3.ListItem { interactive: false; icon: "router"; accent: 2; lobes: 4; headline: Lang.t("Router"); value: cs.now.gw || "–" }
        M3.ListItem { interactive: false; icon: "dns"; accent: 3; lobes: 9; headline: "DNS"; value: (cs.now.dns || []).join(", ") || "–" }
        M3.ListItem { interactive: false; icon: "memory"; accent: 4; lobes: 6; headline: Lang.t("Hardware address"); value: cs.now.mac || "–" }
    }

    // Password.
    Column {
        visible: cs.wifi && cs.secured
        width: parent.width
        spacing: 8
        Label { text: Lang.t("Password") }
        Rectangle {
            width: parent.width; height: 56
            radius: M3.Md.cornerL
            color: M3.Md.surfaceContainer
            M3.Icon { x: 16; anchors.verticalCenter: parent.verticalCenter; name: "key"; color: M3.Md.surfaceVariantInk }
            TextEdit {
                x: 52; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 52 - 64
                readOnly: true; selectByMouse: true
                text: cs.shown ? cs.psk : "••••••••••"
                color: M3.Md.surfaceInk
                selectionColor: M3.Md.primaryContainer
                font.family: cs.shown ? "monospace" : M3.Md.font
                font.pixelSize: 15
                wrapMode: TextEdit.WrapAnywhere
            }
            M3.IconButton {
                anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                icon: cs.shown ? "visibility_off" : "visibility"
                tip: cs.shown ? Lang.t("Hide the password") : Lang.t("Show the password")
                onClicked: cs.reveal()
            }
        }
        SettingsField {
            id: passField
            width: parent.width
            secret: true; icon: "edit"
            hint: Lang.t("New password (empty: keep it)")
            onTextChanged: cs.dPass = text
            onAccepted: cs.save()
            onDismissed: cs.close()
        }
        M3.Txt { visible: cs.passBad; leftPadding: 4; role: "bodySmall"; color: M3.Md.error; text: Lang.t("8 to 63 characters.") }
    }

    // Behaviour.
    M3.ListGroup {
        width: parent.width
        M3.ListItem { icon: "autorenew"; accent: 1; lobes: 9; headline: Lang.t("Connect automatically"); supporting: Lang.t("Whenever it is in reach"); toggle: true; checked: cs.dAuto; onClicked: cs.dAuto = !cs.dAuto }
        M3.ListItem { icon: "data_usage"; accent: 2; lobes: 5; headline: Lang.t("Metered connection"); supporting: Lang.t("Apps that care hold back big downloads and updates"); toggle: true; checked: cs.dMetered; onClicked: cs.dMetered = !cs.dMetered }
    }

    // Private hardware address (Wi-Fi).
    Column {
        visible: cs.wifi
        width: parent.width
        spacing: 8
        Label { text: Lang.t("Hardware address on this network") }
        M3.Segmented {
            width: parent.width; fill: true
            value: cs.dMac === "" ? "default" : cs.dMac
            options: [{ id: "default", label: Lang.t("As set") }, { id: "stable", label: Lang.t("Private") },
                { id: "random", label: Lang.t("New each time") }, { id: "permanent", label: Lang.t("Real") }]
            onPicked: id => cs.dMac = id === "default" ? "" : id
        }
        M3.Txt { width: parent.width; leftPadding: 4; role: "bodySmall"; color: M3.Md.surfaceVariantInk; wrapMode: Text.WordWrap
            text: cs.dMac === "stable" ? Lang.t("A made-up address that stays the same for this network: other networks cannot link you to it.")
                : cs.dMac === "random" ? Lang.t("A new made-up address at every connect. Some networks then ask you to sign in again.")
                : cs.dMac === "permanent" ? Lang.t("The card's own address. Needed by some routers that filter by address.")
                : Lang.t("Follows Private hardware address under This device.") }
    }

    // IP.
    Column {
        width: parent.width
        spacing: 8
        Label { text: Lang.t("IP address") }
        M3.Segmented {
            width: parent.width; fill: true
            value: cs.dMethod
            options: [{ id: "auto", label: Lang.t("Automatic (DHCP)") }, { id: "manual", label: Lang.t("By hand") }]
            onPicked: id => cs.dMethod = id
        }
        Row {
            visible: cs.dMethod === "manual"
            width: parent.width
            spacing: 8
            SettingsField { id: addrField; width: (parent.width - 8) / 2; icon: "lan"; hint: "192.168.1.50/24"; onTextChanged: cs.dAddr = text; onAccepted: gwField.forceFocus() }
            SettingsField { id: gwField; width: (parent.width - 8) / 2; icon: "router"; hint: Lang.t("Router, e.g. 192.168.1.1"); onTextChanged: cs.dGw = text; onAccepted: cs.save() }
        }
        M3.Txt { visible: cs.addrBad || cs.gwBad; leftPadding: 4; role: "bodySmall"; color: M3.Md.error
            text: cs.addrBad ? Lang.t("An address like 192.168.1.50, optionally with /24.") : Lang.t("The router as an address like 192.168.1.1.") }
    }

    // DNS.
    Column {
        width: parent.width
        spacing: 8
        Label { text: "DNS" }
        M3.Segmented {
            width: parent.width; fill: true
            value: cs.dDnsOwn ? "own" : "auto"
            options: [{ id: "auto", label: Lang.t("From the network") }, { id: "own", label: Lang.t("My own") }]
            onPicked: id => cs.dDnsOwn = id === "own"
        }
        SettingsField { id: dnsField; visible: cs.dDnsOwn; width: parent.width; icon: "dns"; hint: "1.1.1.1, 9.9.9.9"; onTextChanged: cs.dDns = text; onAccepted: cs.save() }
        Flow {
            visible: cs.dDnsOwn
            width: parent.width
            spacing: 8
            Repeater {
                model: [{ t: "Cloudflare", v: "1.1.1.1, 1.0.0.1" }, { t: "Quad9", v: "9.9.9.9, 149.112.112.112" }, { t: "Google", v: "8.8.8.8, 8.8.4.4" }]
                M3.Chip { required property var modelData; text: modelData.t; onClicked: dnsField.text = modelData.v }
            }
        }
        M3.Txt { visible: cs.dnsBad; leftPadding: 4; role: "bodySmall"; color: M3.Md.error; text: Lang.t("One or more addresses, separated by commas.") }
    }

    M3.Txt {
        visible: text !== ""
        width: parent.width
        leftPadding: 4
        role: "bodyMedium"
        wrapMode: Text.WordWrap
        color: cs.note === Lang.t("Saved.") ? M3.Md.primary : M3.Md.error
        text: cs.note !== "" ? cs.note : cs.dirty && cs.active ? Lang.t("Saving reconnects for a moment.") : ""
    }

    leading: [
        M3.Button {
            variant: "text"
            icon: "delete"
            text: cs.forgetAsk ? Lang.t("Really forget?") : Lang.t("Forget")
            onClicked: cs.forget()
        }
    ]
    actions: [
        M3.Button { variant: "text"; text: Lang.t("Close"); onClicked: cs.close() },
        M3.Button { text: cs.busy ? Lang.t("Saving…") : Lang.t("Save"); enabled: cs.dirty && cs.valid && !cs.busy; onClicked: cs.save() }
    ]
}
