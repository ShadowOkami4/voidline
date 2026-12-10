import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// You, your password, the language of the system, and printers.
ColumnLayout {
    id: page
    spacing: 24

    property var facts: ({})
    property var locales: []
    property string problem: ""
    property string pendingLang: ""

    function refresh() { read.running = true }
    Component.onCompleted: Keyring.refresh()
    function terminal(command) {
        Quickshell.execDetached(["env", "-u", "QT_SCALE_FACTOR", "-u", "VOIDLINE_UI_SCALE", "-u", "MALLOC_CONF", ...Apps.appEnv,
            Apps.terminal, "-e", "sh", "-c", command + "; echo; echo 'Press Enter to close.'; read _"])
    }
    // "de_DE.UTF-8" -> "Deutsch (Deutschland)" where Qt knows the language.
    function pretty(code) {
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
    // Scanners the system can see. Looking takes a few seconds, so it runs
    // once when the page opens; scanning itself is the scan app's job.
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

    // The account's picture: the one the login screen shows, or ~/.face.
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
        command: ["env", "-u", "QT_SCALE_FACTOR", "-u", "VOIDLINE_UI_SCALE", ...Apps.appEnv, "sh", "-c",
            "f=$(zenity --file-selection --title=\"$1\" --file-filter=\"$2 | *.png *.jpg *.jpeg *.webp *.PNG *.JPG *.JPEG *.WEBP\") || exit 1\n"
            + "cp -f \"$f\" \"$HOME/.face\" && echo \"$HOME/.face\"",
            "sh", Lang.t("Choose your picture"), Lang.t("Pictures")]
        stdout: StdioCollector { onStreamFinished: if (text.trim().length > 0) page.setAccount("SetIconFile", text.trim()) }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 148
        radius: Theme.cornerXXL
        color: Theme.primaryContainer
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 28
            anchors.rightMargin: 28
            spacing: 24
            // Click to choose a picture.
            Item {
                id: avatar
                Layout.preferredWidth: 92
                Layout.preferredHeight: 92
                Blob { anchors.fill: parent; lobes: 9; fill: Theme.primary; visible: face.status !== Image.Ready }
                Label {
                    visible: face.status !== Image.Ready
                    anchors.centerIn: parent
                    text: (page.facts.name || page.facts.user || "?").charAt(0).toUpperCase()
                    font.pixelSize: 40
                    font.weight: Font.Black
                    color: Theme.inkOnPrimary
                }
                ClippingRectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: "transparent"
                    visible: face.status === Image.Ready
                    Image {
                        id: face
                        anchors.fill: parent
                        source: page.picture.length > 0 ? "file://" + page.picture : ""
                        sourceSize.width: 200
                        fillMode: Image.PreserveAspectCrop
                        cache: false
                        asynchronous: true
                    }
                }
                Rectangle {
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    width: 32
                    height: 32
                    radius: 16
                    color: Theme.surface
                    MIcon { anchors.centerIn: parent; icon: "photo_camera"; size: 18; color: Theme.ink }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (!pickPicture.running) pickPicture.running = true
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                // The name; click the pen to change it.
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Label {
                        visible: !page.naming
                        text: page.facts.name || page.facts.user || ""
                        font.pixelSize: 30
                        font.weight: Font.Black
                        color: Theme.inkOnPrimaryContainer
                    }
                    Rectangle {
                        visible: page.naming
                        Layout.fillWidth: true
                        Layout.maximumWidth: 420
                        implicitHeight: 48
                        radius: Theme.cornerM
                        color: Theme.surface
                        border.width: 2
                        border.color: Theme.primary
                        TextInput {
                            id: nameInput
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: 16
                            anchors.verticalCenter: parent.verticalCenter
                            color: Theme.ink
                            selectionColor: Theme.primaryContainer
                            font.family: Theme.font
                            font.features: ({ "liga": 0, "clig": 0 })
                            font.pixelSize: 22
                            font.weight: Font.Bold
                            clip: true
                            onAccepted: {
                                const name = text.replace(/[:,=\n]/g, "").trim()
                                page.naming = false
                                if (name.length > 0 && name !== page.facts.name) page.setAccount("SetRealName", name)
                            }
                            Keys.onEscapePressed: page.naming = false
                        }
                    }
                    IconBtn {
                        icon: page.naming ? "check" : "edit"
                        size: 40
                        tonal: true
                        onClicked: {
                            if (page.naming) { nameInput.accepted(); return }
                            nameInput.text = page.facts.name || ""
                            page.naming = true
                            nameInput.forceActiveFocus()
                            nameInput.selectAll()
                        }
                    }
                }
                Label {
                    Layout.fillWidth: true
                    text: (page.facts.user || "") + (page.facts.host ? Lang.t(" on ") + page.facts.host : "")
                        + (page.facts.admin === "1" ? Lang.t("  ·  administrator") : "")
                    font.weight: Font.DemiBold
                    color: Theme.inkOnPrimaryContainer
                    opacity: 0.85
                }
                Label {
                    Layout.fillWidth: true
                    text: Lang.t("Click the picture to change it. It also shows on the lock screen.")
                    font.pixelSize: Theme.textLabel
                    color: Theme.inkOnPrimaryContainer
                    opacity: 0.7
                }
            }
        }
    }

    Rectangle {
        visible: page.problem.length > 0
        Layout.fillWidth: true
        implicitHeight: 52
        radius: Theme.cornerL
        color: Theme.errorContainer
        Label { anchors.verticalCenter: parent.verticalCenter; x: 20; text: page.problem; font.weight: Font.DemiBold; color: Theme.inkOnErrorContainer }
    }

    SegGroup {
        title: Lang.t("Account")
        SegItem {
            icon: "password"
            hue: 0
            lobes: 8
            title: Lang.t("Change password")
            description: Lang.t("Opens a terminal that asks for the old and the new password.")
            clickable: true
            onClicked: page.terminal("passwd")
            MIcon { icon: "arrow_outward"; size: 22; color: Theme.inkMuted }
        }
        SegItem {
            icon: "lock"
            hue: 1
            lobes: 0
            title: Lang.t("Lock and sign-in")
            description: Lang.t("When the screen locks on its own.")
            clickable: true
            onClicked: Shell.openSettings("lock")
            MIcon { icon: "chevron_right"; size: 22; color: Theme.inkMuted }
        }
    }

    // ---- passwords apps keep ----------------------------------------------------------
    readonly property bool installing: Packages.busy === "gnome-keyring" || Packages.busy === "Seahorse"
    SegGroup {
        title: Lang.t("Passwords")
        SegItem {
            icon: Keyring.running && !Keyring.locked ? "key" : "key_off"
            hue: 2
            lobes: 8
            title: Lang.t("Keyring")
            description: !Keyring.read ? ""
                : !Keyring.installed ? (Keyring.running ? Lang.t("Another keyring keeps the passwords of apps.")
                    : Lang.t("Nothing keeps the passwords of apps safe, so browsers and VS Code store them in plain files or ask every time. Install gnome-keyring; your login unlocks it."))
                : !Keyring.signIn ? Lang.t("Installed, but your login screen does not unlock it, so apps ask for its password once per session.")
                : !Keyring.running || !Keyring.hasFile ? Lang.t("Installed. Log out and back in once: your login then creates and unlocks it.")
                : Keyring.locked ? Lang.t("Locked. Apps ask for its password once; it is the one you sign in with.")
                : Lang.t("Unlocked with your login. Apps keep their passwords here, encrypted.")
            Btn {
                visible: Keyring.read && !Keyring.installed && !Keyring.running
                text: page.installing ? Lang.t("Installing…") : Lang.t("Install")
                filled: true
                enabledInput: Packages.busy === ""
                onClicked: Packages.install({ source: "pacman", id: "gnome-keyring", name: "gnome-keyring" })
            }
        }
        SegItem {
            visible: Keyring.installed && Keyring.apps.length > 0
            icon: "web"
            hue: 4
            lobes: 4
            title: Lang.t("Browsers and editors use it")
            description: Lang.t("%1 keep passwords in plain files on desktops they do not know. This tells them to use the keyring; restart them after.", Keyring.apps.map(a => a.name).join(", "))
            Toggle { checked: Keyring.appsOn; onToggled: v => Keyring.setApps(v) }
        }
        SegItem {
            visible: Keyring.installed
            icon: "passkey"
            hue: 5
            lobes: 0
            title: Lang.t("Saved passwords")
            description: Keyring.manager ? Lang.t("See, copy and delete what apps saved, or change the keyring password.")
                : Lang.t("Needs the app “Seahorse”.")
            clickable: Keyring.manager
            onClicked: Keyring.openManager()
            MIcon { visible: Keyring.manager; icon: "arrow_outward"; size: 22; color: Theme.inkMuted }
            Btn {
                visible: !Keyring.manager
                text: page.installing ? Lang.t("Installing…") : Lang.t("Install")
                enabledInput: Packages.busy === ""
                onClicked: Packages.install({ source: "pacman", id: "seahorse", name: "Seahorse" })
            }
        }
    }

    SegGroup {
        title: Lang.t("Language and region")
        SegItem {
            icon: "language"
            hue: 1
            lobes: 8
            title: Lang.t("Language of Voidline")
            description: Lang.t("Bar, menus and Settings. Changes at once.")
            Dropdown {
                width: 260
                value: Config.language
                options: [{ value: "", label: Lang.t("Same as the system") }].concat(Lang.languages)
                onPicked: v => Config.language = v
            }
        }
        SegItem {
            icon: "translate"
            hue: 2
            lobes: 4
            title: Lang.t("Language of the system")
            description: page.pendingLang.length > 0 ? Lang.t("Changed. Log out and back in to see it everywhere.")
                : Lang.t("Used by apps for text, dates and numbers. Asks for your password.")
            Dropdown {
                width: 260
                value: page.pendingLang || page.facts.lang || ""
                options: page.locales.map(l => ({ value: l, label: page.pretty(l) }))
                onPicked: v => {
                    if (!/^[A-Za-z_@.0-9-]+$/.test(v)) return
                    setLang.command = ["localectl", "set-locale", "LANG=" + v]
                    setLang.running = true
                }
            }
        }
        SegItem {
            icon: "keyboard"
            hue: 3
            lobes: 5
            title: Lang.t("Keyboard layout")
            description: Lang.t("Set on the window manager page; switch layouts with Super + Alt + Space.")
            clickable: true
            onClicked: Shell.openSettings("wm")
            MIcon { icon: "chevron_right"; size: 22; color: Theme.inkMuted }
        }
        SegItem {
            icon: "schedule"
            hue: 4
            lobes: 8
            title: Lang.t("Date, time and time zone")
            clickable: true
            onClicked: Shell.openSettings("datetime")
            MIcon { icon: "chevron_right"; size: 22; color: Theme.inkMuted }
        }
    }

    SegGroup {
        title: Lang.t("Printers and scanners")
        SegItem {
            icon: "print"
            hue: 5
            lobes: 0
            title: Lang.t("Printers")
            description: Lang.t("Add printers, set the default, see what is printing.")
            clickable: true
            onClicked: Shell.openSettings("printers")
            MIcon { icon: "chevron_right"; size: 22; color: Theme.inkMuted }
        }
        SegItem {
            icon: "scanner"
            hue: 0
            lobes: 4
            title: Lang.t("Scanners")
            description: page.facts.scanapp !== "yes" ? Lang.t("Needs the package “simple-scan”.")
                : (page.scanLooking ? Lang.t("Looking for scanners…")
                    : (page.scanners.length > 0 ? page.scanners.join(", ") + Lang.t(". Click to scan.")
                        : Lang.t("No scanner found. Switch it on or plug it in; the scan app also finds network scanners.")))
            clickable: page.facts.scanapp === "yes"
            onClicked: Quickshell.execDetached(["env", "-u", "QT_SCALE_FACTOR", "-u", "VOIDLINE_UI_SCALE", "-u", "MALLOC_CONF", ...Apps.appEnv, "simple-scan"])
            MIcon { visible: page.facts.scanapp === "yes"; icon: "arrow_outward"; size: 22; color: Theme.inkMuted }
        }
    }

    // A text button: tonal or filled.
    component Btn: Pressable {
        id: btn
        property string text: ""
        property bool filled: false
        width: Math.max(92, btnLabel.implicitWidth + 36)
        height: 40
        opacity: enabledInput ? 1 : 0.5
        color: filled ? Theme.primary : Theme.surfaceContainerHighest
        tint: filled ? Theme.inkOnPrimary : Theme.ink
        Label {
            id: btnLabel
            anchors.centerIn: parent
            text: btn.text
            font.pixelSize: Theme.textLabel + 1
            font.weight: Font.DemiBold
            color: btn.filled ? Theme.inkOnPrimary : Theme.ink
        }
    }
}
