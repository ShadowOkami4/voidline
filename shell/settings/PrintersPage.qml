import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// Printers through CUPS: the printers you have, what they are printing, and
// adding new ones. Network printers that speak IPP (almost all from the last
// ten years) need no driver; anything else goes to the printer tool.
// Changing printers needs a member of wheel (or sys); CUPS checks that itself.
ColumnLayout {
    id: page
    spacing: 24

    property var facts: ({})
    property var printers: []
    property var jobs: []
    property string problem: ""
    property string note: ""
    property string confirmRemove: ""

    readonly property bool hasCups: page.facts.cups === "1"
    readonly property bool running: page.facts.running !== undefined && page.facts.running !== "0"
    readonly property bool admin: page.facts.admin !== undefined && page.facts.admin !== "0"

    function refresh() { if (!read.running) read.running = true }
    function app(command) {
        Quickshell.execDetached(["env", "-u", "QT_SCALE_FACTOR", "-u", "VOIDLINE_UI_SCALE", "-u", "MALLOC_CONF", ...Apps.appEnv].concat(command))
    }
    // Runs a CUPS command; `done` is the note shown when it worked.
    function act(command, done) {
        if (act_.running) return
        page.problem = ""
        page.note = ""
        act_.done = done || ""
        act_.command = command
        act_.running = true
    }
    // What the printer itself reports (CUPS "Alerts"), in words. Unknown
    // reasons and plain reports are left out.
    function alertText(alerts) {
        const said = []
        const say = t => { if (said.indexOf(t) < 0) said.push(t) }
        for (const a of alerts) {
            const k = a.replace(/-(warning|error|report)$/, "")
            if (k === "media-empty" || k === "media-needed") say(Lang.t("Out of paper"))
            else if (k === "media-jam") say(Lang.t("Paper jam"))
            else if (k === "marker-supply-empty" || k === "toner-empty") say(Lang.t("Ink or toner empty"))
            else if (k === "marker-supply-low" || k === "toner-low") say(Lang.t("Ink or toner low"))
            else if (/^(door|cover|interlock)-open$/.test(k)) say(Lang.t("A cover is open"))
            else if (k === "offline" || k === "connecting-to-device" || k === "shutdown") say(Lang.t("Not reachable"))
            else if (k === "output-area-full") say(Lang.t("Output tray full"))
        }
        return said.join(", ")
    }
    function human(bytes) {
        const k = Number(bytes) / 1024
        return k < 1024 ? Math.max(1, Math.round(k)) + " KB" : (k / 1024).toFixed(1) + " MB"
    }

    // Everything in one go. Lines are tagged: k (facts), p/d (printer and its
    // details), v (device address), j (job).
    Process {
        id: read
        running: true
        environment: ({ LC_ALL: "C", LANGUAGE: "C" })
        command: ["sh", "-c",
            "command -v lpstat >/dev/null || { echo 'k cups=0'; exit 0; }\n"
            + "echo 'k cups=1'\n"
            + "echo \"k running=$(systemctl is-active cups.socket cups.service 2>/dev/null | grep -c '^active')\"\n"
            + "echo \"k admin=$(id -nG | tr ' ' '\\n' | grep -cxE 'wheel|sys|root')\"\n"
            + "echo \"k tool=$(command -v system-config-printer >/dev/null && echo 1)\"\n"
            + "echo \"k avahi=$(command -v avahi-daemon >/dev/null && systemctl is-active avahi-daemon.service 2>/dev/null)\"\n"
            + "echo \"k default=$(lpstat -d 2>/dev/null | sed -n 's/^.*destination: //p')\"\n"
            // Plain "lpstat -p" first looks for printers on the network, which
            // takes a second per call. Asked by name it answers at once, and
            // CUPS itself lists the queues on this computer.
            + "names=$(command -v ipptool >/dev/null && ipptool -tv ipp://localhost/ get-printers.test 2>/dev/null | sed -n 's/^ *printer-name (nameWithoutLanguage) = //p')\n"
            + "if [ -n \"$names\" ]; then set -- $names; else set --; fi\n"
            + "if [ $# -gt 0 ] || ! command -v ipptool >/dev/null; then\n"
            + "  lpstat -l -p \"$@\" 2>/dev/null | sed 's/^printer /p /; s/^\\t/d /'\n"
            + "  lpstat -v \"$@\" 2>/dev/null | sed 's/^device for /v /'\n"
            + "fi\n"
            + "lpstat -o 2>/dev/null | sed 's/^/j /'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const facts = {}, list = [], jobs = [], uris = {}
                let cur = null
                for (const line of text.split("\n")) {
                    const tag = line.slice(0, 2), rest = line.slice(2)
                    if (tag === "k ") {
                        const i = rest.indexOf("=")
                        if (i > 0) facts[rest.slice(0, i)] = rest.slice(i + 1).trim()
                    } else if (tag === "p ") {
                        // "HP is idle.  enabled since ...", "HP now printing HP-12. ...", "HP disabled since ... -"
                        const m = rest.match(/^(\S+) (is idle|now printing (\S+?)\.?|disabled since)/)
                        if (!m) continue
                        cur = { name: m[1], info: "", state: m[2] === "is idle" ? "idle" : (m[2] === "disabled since" ? "paused" : "printing"),
                            reason: "", uri: "", alerts: [], wantReason: m[2] === "disabled since" }
                        list.push(cur)
                    } else if (tag === "d " && cur) {
                        const d = rest.trim()
                        if (d.startsWith("Description: ")) cur.info = d.slice(13).trim()
                        else if (d.startsWith("Alerts: ")) cur.alerts = d.slice(8).trim().split(/\s+/).filter(a => a !== "none")
                        else if (cur.wantReason) { cur.reason = d; cur.wantReason = false }
                    } else if (tag === "v ") {
                        const i = rest.indexOf(": ")
                        if (i > 0) uris[rest.slice(0, i)] = rest.slice(i + 2).trim()
                    } else if (tag === "j ") {
                        // "HP-12   okami   1024   Thu 10 Dec 2026 12:00:00"
                        const m = rest.match(/^(\S+)-(\d+)\s+(\S+)\s+(\d+)\s+(.*)$/)
                        if (m) jobs.push({ id: m[1] + "-" + m[2], printer: m[1], number: m[2], user: m[3], size: m[4] })
                    }
                }
                for (const p of list) {
                    p.uri = uris[p.name] || ""
                    p.isDefault = p.name === facts["default"]
                    p.jobs = jobs.filter(j => j.printer === p.name).length
                }
                page.facts = facts
                page.printers = list
                page.jobs = jobs
            }
        }
    }
    // A note goes away on its own; a problem stays until the next action.
    Timer {
        interval: 5000
        running: page.note.length > 0 && !page.busy
        onTriggered: page.note = ""
    }
    // While something prints, look again every few seconds.
    Timer {
        interval: 4000
        repeat: true
        running: page.jobs.length > 0 || page.printers.some(p => p.state === "printing")
        onTriggered: page.refresh()
    }

    // The exit code and the error text arrive separately and in any order;
    // whichever comes second reports.
    Process {
        id: act_
        property string done: ""
        property int code: -1
        property string err: ""
        property int parts: 0
        environment: ({ LC_ALL: "C", LANGUAGE: "C" })
        onRunningChanged: if (running) { code = -1; err = ""; parts = 0 }
        stderr: StdioCollector { onStreamFinished: { act_.err = text; if (++act_.parts === 2) act_.report() } }
        onExited: code => { act_.code = code; if (++act_.parts === 2) act_.report() }
        function report() {
            const code = act_.code
            page.busy = false
            page.note = ""
            if (code === 0) page.note = act_.done
            else {
                const why = act_.err.trim().split("\n").pop() || ""
                page.problem = /forbidden|not authorized|authentication|password/i.test(why)
                    ? Lang.t("CUPS did not allow that. Changing printers needs an administrator (the group wheel).")
                    : (/PPD|printer attributes|connect|resolve/i.test(why)
                        ? Lang.t("The printer did not answer, or it needs a driver. Check that it is on, or add it with the printer tool.")
                        : Lang.t("That did not work.") + (why.length > 0 ? "  " + why.replace(/^\S+: /, "") : ""))
            }
            page.refresh()
        }
    }

    // ---- adding printers ----------------------------------------------------------------
    // lpinfo asks every backend; network printers answer within a few seconds.
    property var found: []
    property bool searching: false
    property bool searched: false
    Process {
        id: search
        environment: ({ LC_ALL: "C", LANGUAGE: "C" })
        command: ["sh", "-c", "timeout 40 lpinfo --timeout 8 -l -v </dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = []
                let cur = null
                for (const line of text.split("\n")) {
                    const m = line.match(/^\s*(Device: uri|class|info|make-and-model) = (.*)$/)
                    if (!m) continue
                    if (m[1] === "Device: uri") { cur = { uri: m[2].trim(), info: "", model: "" }; out.push(cur) }
                    else if (cur && m[1] === "info") cur.info = m[2].trim()
                    else if (cur && m[1] === "make-and-model") cur.model = m[2].trim()
                }
                const have = page.printers.map(p => p.uri)
                // Only real devices (a backend alone has no address), not the ones already added.
                page.found = out.filter(d => /^(dnssd|ipps?|usb|socket|lpd):\/\//.test(d.uri) && have.indexOf(d.uri) < 0)
                    .map(d => ({ uri: d.uri, name: d.info || d.model || d.uri, network: !d.uri.startsWith("usb:"),
                        model: d.model !== "Unknown" ? d.model : "" }))
                page.searching = false
                page.searched = true
            }
        }
    }
    function startSearch() {
        if (search.running) return
        page.found = []
        page.searching = true
        page.problem = ""
        search.running = true
    }
    // CUPS queue names: letters, digits, - and _.
    function queueName(text) {
        let n = String(text).replace(/\(driverless\)|@.*$/gi, "").trim().replace(/[^A-Za-z0-9_-]+/g, "_").replace(/^_+|_+$/g, "").slice(0, 60)
        if (n.length === 0) n = "Printer"
        let name = n, i = 2
        while (page.printers.some(p => p.name.toLowerCase() === name.toLowerCase())) name = n + "_" + i++
        return name
    }
    // Driverless ("everywhere") works for IPP printers; for others lpadmin fails
    // and the note says to use the printer tool.
    function add(uri, info) {
        const name = page.queueName(info)
        page.found = page.found.filter(d => d.uri !== uri)
        page.act(["sh", "-c", "lpadmin -p \"$1\" -E -v \"$2\" -m everywhere -D \"$3\" </dev/null || exit 1\n"
            + "[ -n \"$(lpstat -d 2>/dev/null | sed -n 's/^.*destination: //p')\" ] || lpoptions -d \"$1\" >/dev/null",
            "sh", name, uri, info], Lang.t("%1 was added.", info))
        // Driverless setup asks the printer for everything; that takes a moment.
        page.note = Lang.t("Adding %1…", info)
        page.busy = true
    }
    // By address: ask the printer for its name and the path it answers on
    // first, so it is listed as "EPSON ET-2810" and not as its IP.
    Process {
        id: probe
        property string host: ""
        environment: ({ LC_ALL: "C", LANGUAGE: "C" })
        command: ["sh", "-c", "for p in ipp/print ipp ''; do u=\"ipp://$1/$p\"; "
            + "i=$(timeout 8 ipptool -tv \"$u\" get-printer-attributes.test 2>/dev/null) || continue; "
            + "printf '%s\\t%s\\n' \"$u\" \"$(printf '%s\\n' \"$i\" | sed -n 's/^ *printer-info ([^)]*) = //p' | head -n 1)\"; exit 0; done; exit 1", "sh", host]
        property int code: -1
        property string out: ""
        property int parts: 0
        onRunningChanged: if (running) { code = -1; out = ""; parts = 0 }
        stdout: StdioCollector { onStreamFinished: { probe.out = text; if (++probe.parts === 2) probe.report() } }
        onExited: code => { probe.code = code; if (++probe.parts === 2) probe.report() }
        function report() {
            const code = probe.code
            page.busy = false
            page.note = ""
            const line = probe.out.trim().split("\n")[0] || ""
            const tab = line.indexOf("\t")
            if (code !== 0 || tab < 0) {
                page.problem = Lang.t("The printer did not answer, or it needs a driver. Check that it is on, or add it with the printer tool.")
                return
            }
            const info = line.slice(tab + 1).trim()
            page.add(line.slice(0, tab), info.length > 0 ? info : probe.host)
        }
    }
    property bool busy: false
    function addAddress(address) {
        const a = address.trim().replace(/^[a-z]+:\/\//i, "").replace(/\/.*$/, "")
        if (!/^[A-Za-z0-9.:\[\]-]+$/.test(a)) { page.problem = Lang.t("That is not an address. Type something like 192.168.1.20 or printer.local."); return }
        if (probe.running) return
        page.problem = ""
        page.note = Lang.t("Asking %1…", a)
        page.busy = true
        probe.host = a
        probe.running = true
    }

    // ---- the page -----------------------------------------------------------------------
    // Without CUPS, or with CUPS switched off.
    SegGroup {
        visible: page.facts.cups !== undefined && (!page.hasCups || !page.running)
        SegItem {
            icon: "print_disabled"
            hue: 0
            lobes: 8
            title: !page.hasCups ? Lang.t("Printing is not installed") : Lang.t("The print service is off")
            description: !page.hasCups ? Lang.t("Install the package “cups” (Install apps, or ./install.sh --install-deps), then come back here.")
                : Lang.t("Printers can only be used while CUPS runs. Switching it on asks for your password.")
            Btn {
                visible: page.hasCups
                text: Lang.t("Switch on")
                filled: true
                onClicked: page.act(["systemctl", "enable", "--now", "cups.socket", "cups.service"], Lang.t("The print service is on."))
            }
        }
    }

    SegGroup {
        visible: page.hasCups && page.running
        title: Lang.t("Your printers")
        Label {
            Layout.margins: 18
            visible: page.printers.length === 0
            text: Lang.t("No printer added yet. Network printers in your Wi-Fi often show up in print dialogs on their own; to use one everywhere, add it below.")
            wrapMode: Text.Wrap
            Layout.fillWidth: true
            color: Theme.inkMuted
        }
        Repeater {
            model: page.printers
            SegItem {
                id: pr
                required property var modelData
                readonly property bool asking: page.confirmRemove === modelData.name
                readonly property string alert: page.alertText(modelData.alerts)
                icon: alert.length > 0 ? "warning" : (modelData.state === "paused" ? "print_disabled" : "print")
                hue: modelData.isDefault ? 0 : 2
                lobes: modelData.isDefault ? 8 : 4
                dimmed: modelData.state === "paused"
                title: modelData.info || modelData.name
                description: [
                    pr.alert,
                    modelData.state === "printing" ? Lang.t("Printing") : (modelData.state === "paused" ? Lang.t("Paused") + (modelData.reason && modelData.reason !== "Paused" ? ": " + modelData.reason : "") : Lang.t("Ready")),
                    modelData.isDefault ? Lang.t("default") : "",
                    modelData.jobs > 0 ? Lang.t("%1 waiting", modelData.jobs) : "",
                    modelData.uri.startsWith("usb:") ? "USB" : (modelData.uri.length > 0 ? Lang.t("network") : "")
                ].filter(s => s.length > 0).join("  ·  ")

                Row {
                    spacing: 6
                    IconBtn {
                        icon: "star"
                        size: 38
                        selected: pr.modelData.isDefault
                        visible: !pr.asking
                        onClicked: if (!pr.modelData.isDefault) page.act(["lpoptions", "-d", pr.modelData.name], Lang.t("%1 is now the default printer.", pr.title))
                    }
                    IconBtn {
                        icon: pr.modelData.state === "paused" ? "play_arrow" : "pause"
                        size: 38
                        visible: !pr.asking
                        onClicked: page.act([pr.modelData.state === "paused" ? "cupsenable" : "cupsdisable", pr.modelData.name])
                    }
                    IconBtn {
                        icon: "delete"
                        size: 38
                        visible: !pr.asking
                        onClicked: page.confirmRemove = pr.modelData.name
                    }
                    Btn {
                        visible: pr.asking
                        text: Lang.t("Keep")
                        onClicked: page.confirmRemove = ""
                    }
                    Btn {
                        visible: pr.asking
                        text: Lang.t("Remove")
                        danger: true
                        onClicked: {
                            page.confirmRemove = ""
                            page.act(["lpadmin", "-x", pr.modelData.name], Lang.t("%1 was removed.", pr.title))
                        }
                    }
                    Btn {
                        visible: !pr.asking
                        text: Lang.t("Test page")
                        onClicked: page.act(["lp", "-d", pr.modelData.name, "-t", "Voidline test page", "/usr/share/cups/data/testprint"],
                            Lang.t("Test page sent to %1.", pr.title))
                    }
                }
            }
        }
    }

    SegGroup {
        visible: page.hasCups && page.running && page.jobs.length > 0
        title: Lang.t("Printing now")
        Repeater {
            model: page.jobs
            SegItem {
                id: job
                required property var modelData
                icon: "description"
                hue: 1
                lobes: 0
                title: Lang.t("Job %1", modelData.number)
                description: (page.printers.find(p => p.name === modelData.printer) || { info: modelData.printer }).info
                    + "  ·  " + page.human(modelData.size) + "  ·  " + modelData.user
                Btn {
                    text: Lang.t("Cancel")
                    onClicked: page.act(["cancel", job.modelData.id], Lang.t("Job %1 cancelled.", job.modelData.number))
                }
            }
        }
    }

    SegGroup {
        visible: page.hasCups && page.running
        title: Lang.t("Add a printer")
        SegItem {
            icon: "travel_explore"
            hue: 3
            lobes: 8
            title: Lang.t("Search for printers")
            // Without Avahi only USB printers can be found; say so unless a search found some.
            readonly property string avahiHint: page.facts.avahi === ""
                ? Lang.t("Finds USB printers. For network printers install the package “avahi”, or add them by address below.")
                : Lang.t("Finds USB printers. Network printers are only found while Avahi runs; switching it on asks for your password.")
            description: page.searching ? Lang.t("Searching the network and USB… this takes a few seconds.")
                : (page.searched && page.found.length > 0 ? Lang.t("Found %1. Click Add.", page.found.length)
                    : (page.facts.avahi !== undefined && page.facts.avahi !== "active" ? avahiHint
                        : (page.searched ? Lang.t("Nothing new found. Try the address below, or the printer tool.")
                            : Lang.t("Switch the printer on, connect it to the same network or plug it in."))))
            Row {
                spacing: 6
                Btn {
                    visible: page.facts.avahi !== undefined && page.facts.avahi !== "" && page.facts.avahi !== "active"
                    text: Lang.t("Switch on Avahi")
                    onClicked: page.act(["systemctl", "enable", "--now", "avahi-daemon.service"], Lang.t("Avahi is on. Search again to find network printers."))
                }
                Btn {
                    text: page.searching ? Lang.t("Searching…") : (page.searched ? Lang.t("Search again") : Lang.t("Search"))
                    filled: !page.searched
                    enabledInput: !page.searching
                    onClicked: page.startSearch()
                }
            }
        }
        Repeater {
            model: page.found
            SegItem {
                id: dev
                required property var modelData
                icon: modelData.network ? "lan" : "usb"
                hue: 4
                lobes: 4
                title: modelData.name
                description: (modelData.network ? Lang.t("network") : "USB") + (modelData.model.length > 0 && modelData.model !== modelData.name ? "  ·  " + modelData.model : "")
                Btn {
                    text: Lang.t("Add")
                    filled: true
                    onClicked: page.add(dev.modelData.uri, dev.modelData.name)
                }
            }
        }
        // A printer that does not announce itself: by its address.
        SegItem {
            icon: "router"
            hue: 5
            lobes: 5
            title: Lang.t("Add by address")
            description: Lang.t("The IP address or name of a network printer, as shown on its display or settings page.")
            extra: RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 48
                    radius: address.activeFocus ? Theme.cornerM : height / 2
                    color: Theme.surfaceContainerHighest
                    border.width: address.activeFocus ? 2 : 0
                    border.color: Theme.primary
                    Behavior on radius { Spring {} }
                    TextInput {
                        id: address
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: 18
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.ink
                        selectionColor: Theme.primaryContainer
                        font.family: Theme.font
                        font.features: ({ "liga": 0, "clig": 0 })
                        font.pixelSize: Theme.textBody
                        clip: true
                        onAccepted: if (text.trim().length > 0) { page.addAddress(text); text = "" }
                        Label {
                            visible: address.text.length === 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: "192.168.1.20"
                            color: Theme.inkMuted
                        }
                    }
                }
                Btn {
                    text: Lang.t("Add")
                    enabledInput: address.text.trim().length > 0 && !page.busy
                    onClicked: { page.addAddress(address.text); address.text = "" }
                }
            }
        }
        SegItem {
            icon: "build"
            hue: 0
            lobes: 0
            title: Lang.t("Printer tool")
            description: page.facts.tool === "1" ? Lang.t("For printers that need a driver, and for paper size, trays and other options.")
                : Lang.t("Needs the package “system-config-printer”. For printers that need a driver.")
            clickable: page.facts.tool === "1"
            onClicked: page.app(["system-config-printer"])
            MIcon { visible: page.facts.tool === "1"; icon: "arrow_outward"; size: 22; color: Theme.inkMuted }
        }
    }

    // Messages sit below everything, so nothing jumps under the pointer.
    Rectangle {
        visible: page.problem.length > 0
        Layout.fillWidth: true
        implicitHeight: problemText.implicitHeight + 28
        radius: Theme.cornerL
        color: Theme.errorContainer
        Label { id: problemText; anchors.verticalCenter: parent.verticalCenter; x: 20; width: parent.width - 40; text: page.problem; wrapMode: Text.Wrap; font.weight: Font.DemiBold; color: Theme.inkOnErrorContainer }
    }
    Rectangle {
        visible: page.note.length > 0 && page.problem.length === 0
        Layout.fillWidth: true
        implicitHeight: 52
        radius: Theme.cornerL
        color: Theme.primaryContainer
        Label { anchors.verticalCenter: parent.verticalCenter; x: 20; width: parent.width - 40; text: page.note; elide: Text.ElideRight; font.weight: Font.DemiBold; color: Theme.inkOnPrimaryContainer }
    }

    Label {
        visible: page.hasCups && page.running && !page.admin
        Layout.fillWidth: true
        text: Lang.t("You are not an administrator, so CUPS may refuse to add, pause or remove printers. Printing and choosing the default works.")
        wrapMode: Text.Wrap
        color: Theme.inkMuted
    }

    // A text button: tonal, filled (primary) or danger.
    component Btn: Pressable {
        id: btn
        property string text: ""
        property bool filled: false
        property bool danger: false
        width: Math.max(92, btnLabel.implicitWidth + 36)
        height: 40
        opacity: enabledInput ? 1 : 0.5
        color: danger ? Theme.errorContainer : (filled ? Theme.primary : Theme.surfaceContainerHighest)
        tint: danger ? Theme.inkOnErrorContainer : (filled ? Theme.inkOnPrimary : Theme.ink)
        Label {
            id: btnLabel
            anchors.centerIn: parent
            text: btn.text
            font.pixelSize: Theme.textLabel + 1
            font.weight: Font.DemiBold
            color: btn.danger ? Theme.inkOnErrorContainer : (btn.filled ? Theme.inkOnPrimary : Theme.ink)
        }
    }
}
