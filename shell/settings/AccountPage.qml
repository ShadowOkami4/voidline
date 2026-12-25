import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Account & time (Starlight): what used to be "Users & region" and "Date &
// time". You are the hero, a live clock card sits beside you. Below, two
// columns: language, passwords and printers on the left; time, weather,
// alarms, world clock and calendars on the right. No password and no
// keyring content is ever read.
ColumnLayout {
    id: page
    spacing: 32
    readonly property bool wide: width >= 860

    // ---- you ----
    property var facts: ({})
    property var locales: []
    property string problem: ""
    property string pendingLang: ""
    function refresh() { read.running = true }
    Component.onCompleted: Keyring.refresh()
    function terminal(command) {
        Quickshell.execDetached([...Apps.cleanEnv,
            Apps.terminal, "-e", "sh", "-c", command + "; echo; echo 'Press Enter to close.'; read _"])
    }
    // "de_DE.UTF-8" -> "Deutsch (Deutschland)" where Qt knows the language.
    function prettyLocale(code) {
        const l = Qt.locale(code.split(".")[0])
        return l.nativeLanguageName ? l.nativeLanguageName.charAt(0).toUpperCase() + l.nativeLanguageName.slice(1)
            + (l.nativeTerritoryName ? " (" + l.nativeTerritoryName + ")" : "") : code
    }
    Process {
        id: read
        running: true
        command: ["sh", "-c", "echo \"user=$USER\"; echo \"name=$(getent passwd \"$USER\" | cut -d: -f5 | cut -d, -f1)\"; echo \"host=$(cat /etc/hostname 2>/dev/null)\"; p=$(busctl --system get-property org.freedesktop.Accounts /org/freedesktop/Accounts/User$(id -u) org.freedesktop.Accounts.User IconFile 2>/dev/null | cut -d'\"' -f2); [ -f \"$p\" ] && echo \"picture=$p\"; [ -f \"$HOME/.face\" ] && echo \"face=$HOME/.face\"; echo \"admin=$(id -nG | tr ' ' '\\n' | grep -cx wheel)\"; echo \"lang=$(localectl status 2>/dev/null | sed -n 's/.*LANG=//p' | head -n 1)\"; echo \"scanapp=$(command -v simple-scan >/dev/null && echo yes)\"; locale -a 2>/dev/null | grep -i 'utf' | sed 's/^/locale=/'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = {}, list = []
                for (const line of text.split("\n")) {
                    const i = line.indexOf("=")
                    if (i <= 0) continue
                    const k = line.slice(0, i), v = line.slice(i + 1).trim()
                    if (k === "locale") list.push(v.replace(/utf8$/i, "UTF-8"))
                    else out[k] = v
                }
                page.facts = out
                // A new picture under the same name must be read again.
                face.source = ""
                face.source = Qt.binding(() => page.picture.length > 0 ? "file://" + page.picture : "")
                page.locales = list.filter(l => !l.startsWith("C.") && !l.startsWith("POSIX"))
            }
        }
    }
    // Scanners the system can see; looking takes a few seconds.
    property var scanners: []
    property bool scanLooking: true
    Process {
        running: true
        command: ["sh", "-c", "command -v scanimage >/dev/null && LC_ALL=C scanimage -L 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = []
                for (const line of text.split("\n")) {
                    const m = line.match(/^device `[^']*' is an? (.+)$/)
                    if (m) found.push(m[1].replace(/ (flatbed|multi-function|sheetfed|virtual) ?(scanner|peripheral|device)?$/i, "").trim())
                }
                // Webcams show up as scanners too; they are not.
                page.scanners = found.filter((n, i) => !/camera|webcam|video/i.test(n) && found.indexOf(n) === i)
                page.scanLooking = false
            }
        }
    }
    Process {
        id: setLang
        onExited: code => {
            page.problem = code === 0 ? "" : Lang.t("The language was not changed. It needs your password.")
            if (code === 0) page.pendingLang = setLang.command[setLang.command.length - 1].replace("LANG=", "")
            page.refresh()
        }
    }
    readonly property string picture: page.facts.picture || page.facts.face || ""
    property bool naming: false
    // Changing your own picture and name needs no password (AccountsService).
    Process {
        id: account
        onExited: code => {
            page.problem = code === 0 ? "" : Lang.t("That did not work.")
            page.refresh()
        }
    }
    function setAccount(method, value) {
        account.command = ["sh", "-c", "busctl --system call org.freedesktop.Accounts /org/freedesktop/Accounts/User$(id -u) org.freedesktop.Accounts.User \"$1\" s \"$2\"", "sh", method, value]
        account.running = true
    }
    Process {
        id: pickPicture
        command: [...Apps.cleanEnv, "sh", "-c",
            "f=$(zenity --file-selection --title=\"$1\" --file-filter=\"$2 | *.png *.jpg *.jpeg *.webp *.PNG *.JPG *.JPEG *.WEBP\") || exit 1\n"
            + "cp -f \"$f\" \"$HOME/.face\" && echo \"$HOME/.face\"",
            "sh", Lang.t("Choose your picture"), Lang.t("Pictures")]
        stdout: StdioCollector { onStreamFinished: if (text.trim().length > 0) page.setAccount("SetIconFile", text.trim()) }
    }
    function choosePicture() { if (!pickPicture.running) pickPicture.running = true }
    function saveName() {
        const name = nameInput.text.replace(/[:,=\n]/g, "").trim()
        page.naming = false
        if (name.length > 0 && name !== page.facts.name) page.setAccount("SetRealName", name)
    }
    readonly property bool installing: Packages.busy === "gnome-keyring" || Packages.busy === "Seahorse"

    // ---- time (timedatectl; changes ask through the password dialog) ----
    property string zone: ""
    property bool ntp: false
    property bool canNtp: true
    property bool synced: false
    property var zones: []
    property bool picking: false
    readonly property var matches: {
        const q = zoneFilter.text.trim().toLowerCase().replace(/ /g, "_")
        return q.length === 0 ? zones : zones.filter(z => z.toLowerCase().includes(q))
    }
    function pretty(z) { return z.replace(/_/g, " ").replace(/\//g, " / ") }
    function refreshTime() { status.running = true }
    function run(args) {
        problem = ""
        change.command = ["timedatectl"].concat(args)
        change.running = true
    }
    SystemClock { id: clock; precision: SystemClock.Seconds }
    Process {
        id: status
        command: ["timedatectl", "show"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const v = {}
                for (const line of text.split("\n")) {
                    const i = line.indexOf("=")
                    if (i > 0) v[line.slice(0, i)] = line.slice(i + 1)
                }
                page.zone = v.Timezone ?? ""
                page.ntp = v.NTP === "yes"
                page.canNtp = v.CanNTP !== "no"
                page.synced = v.NTPSynchronized === "yes"
            }
        }
    }
    Process {
        command: ["timedatectl", "list-timezones"]
        running: true
        stdout: StdioCollector { onStreamFinished: page.zones = text.split("\n").filter(z => z.length > 0) }
    }
    Process {
        id: change
        onExited: code => {
            if (code !== 0) page.problem = Lang.t("That was not changed. It needs your password.")
            else page.picking = false
            page.refreshTime()
        }
    }
    readonly property string timeFormat: Config.clock24h ? (Config.clockSeconds ? "HH:mm:ss" : "HH:mm") : (Config.clockSeconds ? "h:mm:ss AP" : "h:mm AP")

    // ---- 1. you and the clock ----
    Grid {
        id: top
        Layout.fillWidth: true
        columns: page.wide ? 2 : 1
        spacing: 16
        readonly property real colW: page.wide ? (width - spacing) / 2 : width

        M3.Card {
            width: top.colW; height: 240
            variant: "primary"; radius: M3.Md.cornerXXL
            // The picture: click to choose another.
            M3.Interactive {
                id: avatar
                x: 28; y: 28; width: 96; height: 96
                restRadius: 48; pressedRadius: 36
                color: "transparent"
                tip: Lang.t("Choose your picture")
                onClicked: page.choosePicture()
                Blob { anchors.fill: parent; size: 96; lobes: 9; fill: M3.Md.primary; visible: face.status !== Image.Ready
                    M3.Txt { anchors.centerIn: parent; role: "displaySmall"; emphasized: true; color: M3.Md.primaryInk
                        text: (page.facts.name || page.facts.user || "?").charAt(0).toUpperCase() } }
                ClippingRectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: "transparent"
                    visible: face.status === Image.Ready
                    Image { id: face; anchors.fill: parent; source: page.picture.length > 0 ? "file://" + page.picture : ""; sourceSize.width: 200
                        fillMode: Image.PreserveAspectCrop; cache: false; asynchronous: true }
                }
                Rectangle {
                    anchors.right: parent.right; anchors.bottom: parent.bottom
                    width: 32; height: 32; radius: 16
                    color: M3.Md.surface
                    M3.Icon { anchors.centerIn: parent; name: "photo_camera"; size: 18; color: M3.Md.surfaceInk }
                }
            }
            Column {
                anchors { left: avatar.right; leftMargin: 20; right: parent.right; rightMargin: 24; verticalCenter: avatar.verticalCenter }
                spacing: 2
                Row {
                    visible: !page.naming
                    spacing: 4
                    width: parent.width
                    M3.Txt { anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, parent.width - 48); elide: Text.ElideRight
                        role: "headlineMedium"; emphasized: true; color: M3.Md.primaryContainerInk; text: page.facts.name || page.facts.user || "" }
                    M3.IconButton { anchors.verticalCenter: parent.verticalCenter; icon: "edit"; tip: Lang.t("Change name")
                        onClicked: { nameInput.text = page.facts.name || ""; page.naming = true; nameInput.forceFocus() } }
                }
                SettingsField {
                    id: nameInput
                    visible: page.naming
                    width: parent.width
                    hint: Lang.t("Name")
                    onAccepted: page.saveName()
                    onDismissed: page.naming = false
                }
                M3.Txt { width: parent.width; elide: Text.ElideRight; role: "bodyMedium"; color: M3.Md.primaryContainerInk; opacity: 0.85
                    text: (page.facts.user || "") + (page.facts.host ? Lang.t(" on ") + page.facts.host : "") + (page.facts.admin === "1" ? Lang.t("  ·  administrator") : "") }
            }
            Row {
                x: 28; anchors.bottom: parent.bottom; anchors.bottomMargin: 24
                spacing: 8
                M3.Button { variant: "filled"; icon: "password"; text: Lang.t("Change password"); onClicked: page.terminal("passwd") }
                M3.Button { variant: "tonal"; icon: "add_a_photo"; text: Lang.t("Picture"); onClicked: page.choosePicture() }
            }
        }

        M3.Card {
            width: top.colW; height: 240
            variant: "secondary"; radius: M3.Md.cornerXXL
            Column {
                x: 28; y: 24; width: parent.width - 56
                M3.Txt { width: parent.width; elide: Text.ElideRight; role: "labelLarge"; color: M3.Md.secondaryContainerInk
                    text: (page.zone ? page.pretty(page.zone) + " · " : "") + (!page.ntp ? Lang.t("Set by hand") : page.synced ? Lang.t("In step with internet time.") : Lang.t("Waiting for internet time.")) }
                M3.Txt { role: "displayLarge"; emphasized: true; color: M3.Md.secondaryContainerInk; text: Qt.formatDateTime(clock.date, page.timeFormat) }
                M3.Txt { role: "titleMedium"; color: M3.Md.secondaryContainerInk; text: Lang.date(clock.date, Lang.t("dddd, d MMMM yyyy")) }
            }
            Row {
                x: 28; anchors.bottom: parent.bottom; anchors.bottomMargin: 20
                spacing: 8
                Repeater {
                    model: Config.worldClocks.slice(0, 3)
                    Rectangle {
                        required property string modelData
                        readonly property var at: Clocks.timeIn(modelData, clock.date)
                        width: wc.implicitWidth + 24; height: 44; radius: M3.Md.cornerM
                        color: M3.Md.alpha(M3.Md.secondaryContainerInk, 0.1)
                        Column { id: wc; anchors.centerIn: parent
                            M3.Txt { role: "labelSmall"; text: Clocks.cityOf(parent.parent.modelData); color: M3.Md.secondaryContainerInk; opacity: 0.8 }
                            M3.Txt { role: "labelLarge"; emphasized: true; color: M3.Md.secondaryContainerInk
                                text: parent.parent.at ? Qt.formatDateTime(parent.parent.at, Config.clock24h ? "HH:mm" : "h:mm AP") : "–" } }
                    }
                }
            }
        }
    }

    Rectangle {
        visible: page.problem.length > 0
        Layout.fillWidth: true
        implicitHeight: 56
        radius: M3.Md.cornerL
        color: M3.Md.errorContainer
        M3.Icon { id: warn; x: 20; anchors.verticalCenter: parent.verticalCenter; name: "error"; filled: true; color: M3.Md.errorContainerInk }
        M3.Txt { anchors { left: warn.right; leftMargin: 12; verticalCenter: parent.verticalCenter } role: "bodyLarge"; text: page.problem; color: M3.Md.errorContainerInk }
    }

    GridLayout {
        Layout.fillWidth: true
        columns: page.wide ? 2 : 1
        columnSpacing: 24; rowSpacing: 32

        // ---- 2. left: language, passwords, printers ----
        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: 24
            M3.ListGroup {
                Layout.fillWidth: true
                title: Lang.t("Language and region")
                M3.ListItem {
                    icon: "translate"; accent: 0; lobes: 8
                    headline: Lang.t("Language of Voidline"); supporting: Lang.t("Changes at once.")
                    interactive: false
                    trailing: Component { Dropdown { width: 170; value: Config.language
                        options: [{ value: "", label: Lang.t("Same as the system") }].concat(Lang.languages)
                        onPicked: v => Config.language = v } }
                }
                M3.ListItem {
                    icon: "language"; accent: 2; lobes: 5
                    headline: Lang.t("Language of the system")
                    supporting: page.pendingLang.length > 0 ? Lang.t("Changed. Log out and back in to see it everywhere.") : Lang.t("Asks for your password.")
                    interactive: false
                    trailing: Component { Dropdown { width: 170; value: page.pendingLang || page.facts.lang || ""
                        options: page.locales.map(l => ({ value: l, label: page.prettyLocale(l) }))
                        onPicked: v => {
                            if (!/^[A-Za-z_@.0-9-]+$/.test(v)) return
                            setLang.command = ["localectl", "set-locale", "LANG=" + v]
                            setLang.running = true
                        } } }
                }
                M3.ListItem { icon: "keyboard"; accent: 4; lobes: 4; headline: Lang.t("Keyboard layout"); supporting: "Super + Alt + Space"; chevron: true
                    onClicked: Shell.openSettings("wm") }
            }
            M3.ListGroup {
                Layout.fillWidth: true
                title: Lang.t("Passwords")
                M3.ListItem {
                    icon: Keyring.running ? "key" : "key_off"; accent: 3; lobes: 8
                    implicitHeight: Math.max(72, kText.implicitHeight + 28)
                    interactive: false
                    Column {
                        id: kText
                        anchors { left: parent.left; leftMargin: 72; right: parent.right; rightMargin: kInstall.visible ? kInstall.width + 32 : 16; verticalCenter: parent.verticalCenter }
                        M3.Txt { width: parent.width; role: "bodyLarge"; text: Lang.t("Keyring") }
                        M3.Txt {
                            width: parent.width
                            visible: text !== ""
                            role: "bodyMedium"; wrapMode: Text.WordWrap; color: M3.Md.surfaceVariantInk
                            text: !Keyring.read ? ""
                                : !Keyring.installed ? (Keyring.running ? Lang.t("Another keyring keeps the passwords of apps.")
                                    : Lang.t("Nothing keeps the passwords of apps safe, so browsers and VS Code store them in plain files or ask every time. Install gnome-keyring; your login unlocks it."))
                                : !Keyring.signIn ? Lang.t("Installed, but your login screen does not unlock it, so apps ask for its password once per session.")
                                : !Keyring.running || !Keyring.hasFile ? Lang.t("Installed. Log out and back in once: your login then creates and unlocks it.")
                                : Lang.t("Unlocks with your login. Apps keep their passwords here, encrypted.")
                        }
                    }
                    M3.Button {
                        id: kInstall
                        visible: Keyring.read && !Keyring.installed && !Keyring.running
                        anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                        text: page.installing ? Lang.t("Installing…") : Lang.t("Install")
                        enabled: Packages.busy === ""
                        onClicked: Packages.install({ source: "pacman", id: "gnome-keyring", name: "gnome-keyring" })
                    }
                }
                M3.ListItem {
                    visible: Keyring.installed && Keyring.apps.length > 0
                    icon: "web"; accent: 4; lobes: 4
                    headline: Lang.t("Browsers and editors use it")
                    supporting: Keyring.apps.map(a => a.name).join(", ")
                    toggle: true; checked: Keyring.appsOn
                    onClicked: Keyring.setApps(!Keyring.appsOn)
                }
                M3.ListItem {
                    visible: Keyring.installed
                    icon: "passkey"; accent: 5; lobes: 0
                    headline: Lang.t("Saved passwords")
                    supporting: Keyring.manager ? Lang.t("See, copy and delete what apps saved, or change the keyring password.") : Lang.t("Needs the app “Seahorse”.")
                    interactive: Keyring.manager
                    onClicked: Keyring.openManager()
                    trailing: Component { Item {
                        implicitWidth: Keyring.manager ? 24 : sInstall.implicitWidth; implicitHeight: 40
                        M3.Icon { visible: Keyring.manager; anchors.centerIn: parent; name: "arrow_outward"; color: M3.Md.surfaceVariantInk }
                        M3.Button { id: sInstall; visible: !Keyring.manager; anchors.centerIn: parent; variant: "tonal"
                            text: page.installing ? Lang.t("Installing…") : Lang.t("Install"); enabled: Packages.busy === ""
                            onClicked: Packages.install({ source: "pacman", id: "seahorse", name: "Seahorse" }) }
                    } }
                }
                M3.ListItem { icon: "lock"; accent: 1; lobes: 5; headline: Lang.t("Lock and sign-in"); supporting: Lang.t("When the screen locks on its own."); chevron: true
                    onClicked: Shell.openSettings("lock") }
            }
            M3.ListGroup {
                Layout.fillWidth: true
                title: Lang.t("Printers and scanners")
                M3.ListItem { icon: "print"; accent: 5; lobes: 0; headline: Lang.t("Printers"); supporting: Lang.t("Add printers, set the default, see what is printing."); chevron: true
                    onClicked: Shell.openSettings("printers") }
                M3.ListItem {
                    icon: "scanner"; accent: 0; lobes: 4
                    headline: Lang.t("Scanners")
                    supporting: page.facts.scanapp !== "yes" ? Lang.t("Needs the package “simple-scan”.")
                        : page.scanLooking ? Lang.t("Looking for scanners…")
                        : page.scanners.length > 0 ? page.scanners.join(", ") + Lang.t(". Click to scan.")
                        : Lang.t("No scanner found.")
                    interactive: page.facts.scanapp === "yes"
                    onClicked: Quickshell.execDetached([...Apps.cleanEnv, "simple-scan"])
                    trailing: Component { M3.Icon { visible: page.facts.scanapp === "yes"; name: "arrow_outward"; color: M3.Md.surfaceVariantInk } }
                }
            }
        }

        // ---- 3. right: time, weather, alarms, world clock, calendars ----
        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: 24
            M3.ListGroup {
                Layout.fillWidth: true
                title: Lang.t("Date and time")
                M3.ListItem {
                    visible: page.canNtp
                    icon: "sync"; accent: 0; lobes: 9
                    headline: Lang.t("Set time automatically")
                    supporting: !page.ntp ? Lang.t("The clock runs on its own.") : (page.synced ? Lang.t("In step with internet time.") : Lang.t("Waiting for internet time."))
                    toggle: true; checked: page.ntp
                    onClicked: page.run(["set-ntp", page.ntp ? "false" : "true"])
                }
                M3.ListItem {
                    icon: "public"; accent: 2; lobes: 4
                    headline: Lang.t("Time zone")
                    supporting: page.zone.length > 0 ? page.pretty(page.zone) : Lang.t("Unknown")
                    trailing: Component { M3.Icon { name: page.picking ? "expand_less" : "expand_more"; color: M3.Md.surfaceVariantInk } }
                    onClicked: { page.picking = !page.picking; if (page.picking) zoneFilter.forceFocus() }
                }
                // The time zone picker.
                Rectangle {
                    property bool first: false
                    property bool last: false
                    visible: page.picking
                    width: parent.width
                    height: pick.implicitHeight + 24
                    radius: M3.Md.cornerXS
                    color: M3.Md.surfaceContainer
                    ColumnLayout {
                        id: pick
                        x: 12; y: 12; width: parent.width - 24
                        spacing: 8
                        SettingsField {
                            id: zoneFilter
                            Layout.fillWidth: true
                            icon: "search"
                            hint: Lang.t("Search city or region")
                            onDismissed: page.picking = false
                            onAccepted: if (page.matches.length > 0) page.run(["set-timezone", page.matches[0]])
                        }
                        ListView {
                            id: zoneList
                            Layout.fillWidth: true
                            implicitHeight: Math.min(280, contentHeight)
                            onVisibleChanged: if (visible && zoneFilter.text.length === 0) positionViewAtIndex(Math.max(0, page.zones.indexOf(page.zone)), ListView.Center)
                            clip: true
                            spacing: 2
                            boundsBehavior: Flickable.StopAtBounds
                            SettingsWheel { view: zoneList }
                            QQC.ScrollBar.vertical: SettingsScrollBar {}
                            model: page.matches
                            delegate: M3.Interactive {
                                id: zoneRow
                                required property string modelData
                                readonly property bool current: modelData === page.zone
                                width: ListView.view.width - 12
                                height: 44
                                restRadius: M3.Md.cornerM
                                color: current ? M3.Md.secondaryContainer : "transparent"
                                ink: current ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk
                                onClicked: page.run(["set-timezone", modelData])
                                M3.Txt { x: 16; anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; emphasized: zoneRow.current
                                    text: page.pretty(zoneRow.modelData); color: zoneRow.ink }
                                M3.Icon { visible: zoneRow.current; anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } name: "check"; color: zoneRow.ink }
                            }
                        }
                        M3.Txt { visible: page.matches.length === 0; role: "bodyMedium"; text: Lang.t("No time zone matches"); color: M3.Md.surfaceVariantInk }
                    }
                }
                M3.ListItem { icon: "schedule"; accent: 4; lobes: 8; headline: Lang.t("24-hour clock")
                    supporting: Config.clock24h ? Lang.t("Shown as 19:30") : Lang.t("Shown as 7:30 PM")
                    toggle: true; checked: Config.clock24h; onClicked: Config.clock24h = !Config.clock24h }
                M3.ListItem { icon: "timer_10_select"; accent: 1; lobes: 5; headline: Lang.t("Show seconds"); supporting: Lang.t("Updates the bar every second.")
                    toggle: true; checked: Config.clockSeconds; onClicked: Config.clockSeconds = !Config.clockSeconds }
            }

            M3.ListGroup {
                Layout.fillWidth: true
                title: Lang.t("Weather")
                M3.ListItem {
                    icon: "partly_cloudy_day"; accent: 5; lobes: 9
                    headline: Lang.t("Weather in the calendar")
                    supporting: Config.weatherPlace.length === 0 ? Lang.t("Only the town's name is sent to open-meteo.com.")
                        : (Weather.ready ? Weather.temperature + "°, " + Weather.words(Weather.code) + " · " + Weather.where : (Weather.problem || Lang.t("Looking it up…")))
                    interactive: false
                    trailing: Component { SettingsField { width: 160; hint: Lang.t("Town"); text: Config.weatherPlace
                        onAccepted: Config.weatherPlace = text.trim() } }
                }
            }

            M3.ListGroup {
                Layout.fillWidth: true
                title: Lang.t("Alarms")
                Repeater {
                    model: Clocks.alarms
                    M3.ListItem {
                        id: alarm
                        required property var modelData
                        icon: "alarm"; accent: 0; lobes: 4
                        headline: modelData.time
                        supporting: (modelData.repeat === "daily" ? Lang.t("Every day") : (modelData.repeat === "weekdays" ? Lang.t("Monday to Friday") : Lang.t("Once")))
                        interactive: false
                        trailing: Component { Row {
                            spacing: 6
                            TimeField { anchors.verticalCenter: parent.verticalCenter; value: alarm.modelData.time; onPicked: v => Clocks.setAlarm(alarm.modelData.index, { time: v, on: true }) }
                            M3.IconButton { anchors.verticalCenter: parent.verticalCenter; icon: "repeat"; tip: Lang.t("Repeat")
                                onClicked: Clocks.setAlarm(alarm.modelData.index, { repeat: ({ "": "daily", daily: "weekdays", weekdays: "" })[alarm.modelData.repeat] ?? "" }) }
                            M3.Switch { anchors.verticalCenter: parent.verticalCenter; checked: alarm.modelData.on; onToggled: Clocks.setAlarm(alarm.modelData.index, { on: !alarm.modelData.on }) }
                            M3.IconButton { anchors.verticalCenter: parent.verticalCenter; icon: "delete"; tip: Lang.t("Delete"); onClicked: Clocks.removeAlarm(alarm.modelData.index) }
                        } }
                    }
                }
                M3.ListItem {
                    icon: "alarm_add"; accent: 2; lobes: 8
                    headline: Lang.t("New alarm")
                    supporting: Lang.t("The computer has to be awake for it.")
                    interactive: false
                    trailing: Component { Row {
                        spacing: 8
                        TimeField { id: newAlarm; anchors.verticalCenter: parent.verticalCenter; value: "07:00"; onPicked: v => value = v }
                        M3.Button { anchors.verticalCenter: parent.verticalCenter; icon: "add"; text: Lang.t("Add"); onClicked: Clocks.addAlarm(newAlarm.value, "daily") }
                    } }
                }
            }

            M3.ListGroup {
                Layout.fillWidth: true
                title: Lang.t("World clock")
                Repeater {
                    model: Config.worldClocks
                    M3.ListItem {
                        id: other
                        required property string modelData
                        readonly property var at: Clocks.timeIn(modelData, clock.date)
                        icon: "travel_explore"; accent: 2; lobes: 5
                        headline: Clocks.cityOf(modelData)
                        supporting: page.pretty(modelData) + "  ·  " + Clocks.difference(modelData, clock.date)
                        interactive: false
                        trailing: Component { Row {
                            spacing: 8
                            M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleLarge"; emphasized: true; color: M3.Md.primary
                                text: other.at ? Qt.formatDateTime(other.at, Config.clock24h ? "HH:mm" : "h:mm AP") : "–" }
                            M3.IconButton { anchors.verticalCenter: parent.verticalCenter; icon: "delete"; tip: Lang.t("Delete")
                                onClicked: Config.worldClocks = Config.worldClocks.filter(z => z !== other.modelData) }
                        } }
                    }
                }
                Rectangle {
                    property bool first: false
                    property bool last: true
                    width: parent.width
                    height: cityCol.implicitHeight + 24
                    topLeftRadius: first ? M3.Md.cornerL : M3.Md.cornerXS; topRightRadius: topLeftRadius
                    bottomLeftRadius: M3.Md.cornerL; bottomRightRadius: M3.Md.cornerL
                    color: M3.Md.surfaceContainer
                    Column {
                        id: cityCol
                        x: 16; y: 12; width: parent.width - 32
                        spacing: 8
                        SettingsField { id: city; width: parent.width; icon: "add_location_alt"; hint: Lang.t("Add a place: type a city") }
                        Flow {
                            width: parent.width
                            visible: city.text.trim().length >= 2
                            spacing: 6
                            Repeater {
                                model: {
                                    const q = city.text.trim().toLowerCase().replace(/ /g, "_")
                                    return q.length < 2 ? [] : page.zones.filter(z => z.toLowerCase().includes(q) && !Config.worldClocks.includes(z)).slice(0, 8)
                                }
                                M3.Chip {
                                    required property string modelData
                                    text: page.pretty(modelData)
                                    icon: "add"
                                    onClicked: { Config.worldClocks = Config.worldClocks.concat([modelData]); city.text = "" }
                                }
                            }
                        }
                    }
                }
            }

            M3.ListGroup {
                Layout.fillWidth: true
                title: Lang.t("Calendar")
                M3.ListItem { icon: "notifications_active"; accent: 1; lobes: 6; headline: Lang.t("Remind me of events")
                    supporting: Lang.t("A notification ten minutes before an event with a time.")
                    toggle: true; checked: Config.eventReminders; onClicked: Config.eventReminders = !Config.eventReminders }
                Repeater {
                    model: Config.calendars
                    M3.ListItem {
                        id: feed
                        required property string modelData
                        icon: "event_repeat"; accent: 2; lobes: 7
                        // Only the host is shown: the rest of such an address is a secret key.
                        headline: modelData.startsWith("/") ? modelData.replace(/^.*\//, "") : modelData.replace(/^[a-z]+:\/\//, "").replace(/\/.*$/, "")
                        supporting: Events.loading ? Lang.t("Reading…") : (Events.problem || Lang.t("Shown in the calendar, read again every half hour."))
                        interactive: false
                        trailing: Component { M3.IconButton { icon: "delete"; tip: Lang.t("Delete"); onClicked: Config.calendars = Config.calendars.filter(c => c !== feed.modelData) } }
                    }
                }
                Rectangle {
                    property bool first: false
                    property bool last: true
                    width: parent.width
                    height: calCol.implicitHeight + 24
                    topLeftRadius: M3.Md.cornerXS; topRightRadius: M3.Md.cornerXS
                    bottomLeftRadius: M3.Md.cornerL; bottomRightRadius: M3.Md.cornerL
                    color: M3.Md.surfaceContainer
                    Column {
                        id: calCol
                        x: 16; y: 12; width: parent.width - 32
                        spacing: 6
                        SettingsField {
                            id: calLink
                            width: parent.width
                            icon: "add_link"
                            hint: "https://…/basic.ics"
                            onAccepted: {
                                const t = text.trim()
                                if (/^(https?:\/\/|webcal:\/\/|\/)\S+$/.test(t) && !Config.calendars.includes(t)) { Config.calendars = Config.calendars.concat([t]); text = "" }
                            }
                        }
                        M3.Txt { width: parent.width; wrapMode: Text.WordWrap; role: "bodySmall"; color: M3.Md.surfaceVariantInk
                            text: Lang.t("Paste its iCal address (ends in .ics), from Google, Nextcloud or your school. It is only read, never changed.") }
                    }
                }
            }
        }
    }
}
