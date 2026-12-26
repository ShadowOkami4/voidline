import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import SddmComponents 2.0

// Voidline login screen for SDDM (Qt 6), as the prototype draws it
// (LoginMock). Self-contained: it cannot use the shell's files or colours,
// so the shapes it needs live in this folder and the colours come from
// `accent=` in theme.conf.
//
// Two moments: resting (the time, large) and asking (your picture in a
// turning cookie, the password). Any key or click goes from resting to
// asking; a minute without input goes back. Corners: the mark top left,
// session and keyboard layout bottom left, power bottom right. The
// background is the logo intro's void with its shapes (VoidBack), so the
// login, the welcome and the showcase look like one thing; `background=`
// in theme.conf puts a picture there instead.
Rectangle {
    id: root
    width: 1920
    height: 1080
    color: "#08070c"

    // ---- look ---------------------------------------------------------------------
    readonly property color accent: config.accent || "#8E6BFF"
    // a lighter tint of the accent, for text and marks on the dark
    readonly property color accentSoft: Qt.tint(accent, Qt.rgba(1, 1, 1, 0.45))
    readonly property color accentInk: "#1b0d4a"
    readonly property color ink: "#ece6f6"
    readonly property color inkMuted: "#b8b0c8"
    readonly property color glass: Qt.rgba(1, 1, 1, 0.08)
    readonly property color glassHigh: Qt.rgba(1, 1, 1, 0.14)
    readonly property color bad: "#FFB4AB"
    readonly property string textFont: "Noto Sans"
    readonly property string iconFont: "Material Symbols Rounded"
    readonly property bool clock24: config.clock24h !== "false"
    // German or English, from the system's language
    readonly property bool german: Qt.locale().name.startsWith("de")
    readonly property var words: ({ "Press a key or click": "Taste drücken oder klicken", "Who is there?": "Wer ist da?", "Name": "Name", "Password": "Passwort", "Sign in": "Anmelden", "Signing in…": "Anmeldung läuft…", "Caps Lock is on": "Feststelltaste ist an", "That password did not work": "Das Passwort stimmt nicht", "Someone else": "Jemand anderes", "Sleep": "Energie sparen", "Restart": "Neu starten", "Shut down": "Ausschalten", "Session": "Sitzung", "Keyboard layout": "Tastaturbelegung" })
    function tr(text) { return german && words[text] ? words[text] : text }
    // The size of everything: from the resolution, a little smaller on a small
    // screen (a laptop: its diagonal in mm, when the screen reports a sane one),
    // times scale= from theme.conf.user, which Voidline Settings writes.
    readonly property real fit: Math.max(0.6, Math.min(width / 1920, height / 1200))
    readonly property real diagonal: Math.sqrt(width * width + height * height) / Math.max(0.1, Screen.pixelDensity)
    readonly property real small: diagonal > 250 && diagonal < 3000 ? Math.max(0.7, Math.min(1, diagonal / 600)) : 1
    readonly property real chosen: { const v = parseFloat(config.scale); return v >= 0.5 && v <= 2 ? v : 1 }
    readonly property real u: fit * small * chosen

    // ---- state --------------------------------------------------------------------
    property bool asking: false
    property bool busy: false
    property bool wrong: false
    property string note: ""
    property int session: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
    property int who: 0                 // index into the user list; -1 = type a name
    property string menu: ""            // "" | "session" | "layout"
    property date now: new Date()

    // Motion: a soft spring-like curve used everywhere.
    readonly property var curve: [0.2, 0, 0, 1, 1, 1]

    function wake() {
        if (!asking) asking = true
        idle.restart()
        if (who < 0) name.grab(); else pass.grab()
    }
    function login() {
        const user = who >= 0 && users.count > 0 ? users.itemAt(who).name : name.text.trim()
        if (user.length === 0) { name.grab(); return }
        busy = true; wrong = false; note = ""
        sddm.login(user, pass.text, session)
    }

    Timer { interval: 1000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.now = new Date() }
    // Back to resting after a minute without input, if nothing was typed.
    Timer { id: idle; interval: 60000; onTriggered: if (!root.busy && pass.text.length === 0) { root.asking = false; root.menu = "" } }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.busy = false; root.wrong = true
            root.note = root.tr("That password did not work")
            pass.text = ""; shake.restart(); pass.grab()
        }
        function onLoginSucceeded() { root.busy = false; root.note = "" }
    }

    // ---- models read into plain lists -------------------------------------------------
    Repeater {
        id: users
        model: userModel
        Item {
            required property string name
            required property string realName
            required property string icon
            required property int index
            readonly property string shown: realName.length > 0 ? realName : name
        }
    }
    Repeater {
        id: sessions
        model: sessionModel
        Item { required property string name; required property int index }
    }
    readonly property string sessionName: sessions.count > 0 && sessions.itemAt(session) ? sessions.itemAt(session).name : root.tr("Session")
    readonly property var current: who >= 0 && users.count > 0 ? users.itemAt(who) : null
    Component.onCompleted: {
        for (let i = 0; i < users.count; i++)
            if (users.itemAt(i).name === userModel.lastUser) who = i
        if (users.count === 0) who = -1
    }

    // ---- background ------------------------------------------------------------------------
    readonly property bool ownBackground: !config.background || config.background.length === 0
    VoidBack {
        anchors.fill: parent
        visible: root.ownBackground
        opacity: 1 - 0.45 * root.a
    }
    Image {
        anchors.fill: parent
        visible: !root.ownBackground
        source: root.ownBackground ? "" : config.background
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        opacity: 1 - 0.45 * root.a
    }
    // A dark halo in the middle, so the time and the field read over the shapes.
    Canvas {
        anchors.centerIn: parent
        width: 1500 * root.u; height: 900 * root.u
        onWidthChanged: requestPaint()
        onPaint: {
            const c = getContext("2d"); c.reset()
            c.translate(width / 2, height / 2); c.scale(width / height, 1)
            const r = height / 2, gr = c.createRadialGradient(0, 0, 0, 0, 0, r)
            gr.addColorStop(0, "rgba(8,7,12,0.92)"); gr.addColorStop(.5, "rgba(8,7,12,0.85)"); gr.addColorStop(1, "rgba(8,7,12,0)")
            c.fillStyle = gr; c.fillRect(-r, -r, 2 * r, 2 * r)
        }
    }

    // resting 0 → asking 1
    property real a: asking ? 1 : 0
    Behavior on a { NumberAnimation { duration: 450; easing.type: Easing.BezierSpline; easing.bezierCurve: root.curve } }

    // ---- parts --------------------------------------------------------------------------------
    component Glyph: Text {
        color: root.ink
        font.family: root.iconFont
        font.pixelSize: 22 * root.u
    }

    // A glass pill with an icon and a word (session, layout, people).
    component Pill: Rectangle {
        id: pill
        property string glyph: ""
        property string label: ""
        property bool on: false
        // a person: their initial on a small coloured cookie
        property string initial: ""
        property color dot: root.accentSoft
        signal clicked()
        width: row.implicitWidth + 32 * root.u
        height: 48 * root.u
        radius: height / 2
        color: on ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.3) : (tap.containsMouse ? root.glassHigh : root.glass)
        border.width: activeFocus ? 2 : 1
        border.color: activeFocus ? root.accentSoft : Qt.rgba(1, 1, 1, 0.08)
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: label
        Keys.onReturnPressed: clicked()
        Keys.onSpacePressed: clicked()
        Behavior on color { ColorAnimation { duration: 160 } }
        Row {
            id: row
            anchors.centerIn: parent
            spacing: 10 * root.u
            Item {
                visible: pill.initial.length > 0
                width: 28 * root.u; height: 28 * root.u
                anchors.verticalCenter: parent.verticalCenter
                Cookie { anchors.fill: parent; lobes: 5; fill: pill.dot }
                Text { anchors.centerIn: parent; text: pill.initial; color: "#08070c"; font.family: root.textFont; font.pixelSize: 14 * root.u; font.weight: Font.Black }
            }
            Glyph { visible: pill.glyph.length > 0; anchors.verticalCenter: parent.verticalCenter; text: pill.glyph; font.pixelSize: 20 * root.u; color: root.accentSoft }
            Text { anchors.verticalCenter: parent.verticalCenter; text: pill.label; color: root.ink; font.family: root.textFont; font.pixelSize: 17 * root.u; font.weight: Font.DemiBold }
        }
        MouseArea { id: tap; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.wake(); pill.clicked() } }
    }

    // A round glass button; `strong` is the accent one (shut down).
    component Round: Rectangle {
        id: round
        property string glyph: ""
        property string tip: ""
        property bool strong: false
        signal clicked()
        width: 56 * root.u; height: 56 * root.u
        radius: (strong || tap.pressed ? 18 : 28) * root.u
        color: strong ? root.accent : (tap.containsMouse ? root.glassHigh : root.glass)
        border.width: strong ? 0 : (activeFocus ? 2 : 1)
        border.color: activeFocus ? root.accentSoft : Qt.rgba(1, 1, 1, 0.08)
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: tip
        Keys.onReturnPressed: clicked()
        Keys.onSpacePressed: clicked()
        Behavior on radius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Glyph { anchors.centerIn: parent; text: round.glyph; font.pixelSize: 24 * root.u; color: round.strong ? "#ffffff" : root.ink }
        // The tip floats above on hover.
        Rectangle {
            visible: tap.containsMouse && round.tip.length > 0
            anchors.bottom: parent.top; anchors.bottomMargin: 8 * root.u
            anchors.horizontalCenter: parent.horizontalCenter
            width: tipText.implicitWidth + 20 * root.u; height: 30 * root.u; radius: height / 2
            color: Qt.rgba(0.13, 0.12, 0.17, 0.92)
            Text { id: tipText; anchors.centerIn: parent; text: round.tip; color: root.ink; font.family: root.textFont; font.pixelSize: 13 * root.u }
        }
        MouseArea { id: tap; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.wake(); round.clicked() } }
    }

    // A text field as a glass pill.
    component Field: Rectangle {
        id: box
        property alias text: input.text
        property alias echoMode: input.echoMode
        property alias input: input
        property string hint: ""
        property real rightRoom: 0
        signal accepted()
        function grab() { input.forceActiveFocus() }
        height: 72 * root.u
        radius: height / 2
        color: Qt.rgba(1, 1, 1, 0.1)
        border.width: 2
        border.color: root.wrong ? root.bad : (input.activeFocus ? root.accentSoft : Qt.rgba(1, 1, 1, 0.08))
        Behavior on border.color { ColorAnimation { duration: 160 } }
        TextInput {
            id: input
            anchors.left: parent.left; anchors.leftMargin: 28 * root.u
            anchors.right: parent.right; anchors.rightMargin: 20 * root.u + box.rightRoom
            anchors.verticalCenter: parent.verticalCenter
            font.family: root.textFont
            color: root.ink
            selectionColor: root.accent
            selectedTextColor: "#ffffff"
            passwordCharacter: "●"
            font.pixelSize: (echoMode === TextInput.Password && text.length > 0 ? 16 : 22) * root.u
            font.letterSpacing: echoMode === TextInput.Password && text.length > 0 ? 4 * root.u : 0
            clip: true
            Accessible.name: box.hint
            onAccepted: box.accepted()
            onTextChanged: { root.wrong = false; idle.restart() }
            Text {
                visible: input.text.length === 0
                anchors.verticalCenter: parent.verticalCenter
                text: box.hint
                color: root.inkMuted
                font.family: root.textFont
                font.pixelSize: 22 * root.u
            }
        }
    }

    // ---- corners ------------------------------------------------------------------------------
    // Top left: the Voidline mark.
    Row {
        x: 48 * root.u; y: 44 * root.u
        spacing: 14 * root.u
        Image { source: "logo-full.png"; width: 44 * root.u; height: 44 * root.u; sourceSize: Qt.size(88, 88); smooth: true; mipmap: true; anchors.verticalCenter: parent.verticalCenter }
        Text { text: "VOIDLINE"; color: root.ink; font.family: root.textFont; font.styleName: "ExtraCondensed Black"; font.weight: Font.Black; font.pixelSize: 34 * root.u; anchors.verticalCenter: parent.verticalCenter }
    }

    // Bottom left: session and keyboard layout, each folding out a list upwards.
    Row {
        id: leftCorner
        x: 48 * root.u
        anchors.bottom: parent.bottom; anchors.bottomMargin: 44 * root.u
        spacing: 10 * root.u
        Pill {
            id: sessionChip
            glyph: "desktop_windows"
            label: root.sessionName
            on: root.menu === "session"
            onClicked: root.menu = root.menu === "session" ? "" : "session"
        }
        Pill {
            id: layoutChip
            visible: keyboard.layouts.length > 0
            glyph: "keyboard"
            label: keyboard.layouts.length > 0 && keyboard.layouts[keyboard.currentLayout] ? keyboard.layouts[keyboard.currentLayout].longName : ""
            on: root.menu === "layout"
            onClicked: if (keyboard.layouts.length > 1) root.menu = root.menu === "layout" ? "" : "layout"
        }
    }

    // Bottom right: sleep, restart, shut down.
    Row {
        anchors.right: parent.right; anchors.rightMargin: 48 * root.u
        anchors.bottom: parent.bottom; anchors.bottomMargin: 40 * root.u
        spacing: 10 * root.u
        Round { visible: sddm.canSuspend; glyph: "bedtime"; tip: root.tr("Sleep"); onClicked: sddm.suspend() }
        Round { visible: sddm.canReboot; glyph: "restart_alt"; tip: root.tr("Restart"); onClicked: sddm.reboot() }
        Round { visible: sddm.canPowerOff; glyph: "power_settings_new"; tip: root.tr("Shut down"); strong: true; onClicked: sddm.powerOff() }
    }

    // ---- resting: the time, large, and a breathing hint -----------------------------------------
    Item {
        anchors.fill: parent
        opacity: 1 - root.a
        visible: opacity > 0
        scale: 1 + 0.06 * root.a
        Column {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -40 * root.u
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDateTime(root.now, root.clock24 ? "HH:mm" : "h:mm")
                color: root.ink
                font.family: root.textFont; font.styleName: "ExtraCondensed Black"; font.weight: Font.Black
                font.pixelSize: 330 * root.u
                lineHeightMode: Text.ProportionalHeight; lineHeight: 0.85
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: (root.german ? Qt.locale("de_DE") : Qt.locale()).toString(root.now, root.german ? "dddd, d. MMMM" : "dddd, d MMMM")
                color: root.accentSoft
                font.family: root.textFont; font.pixelSize: 40 * root.u; font.weight: Font.DemiBold
            }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom; anchors.bottomMargin: 120 * root.u
            spacing: 12 * root.u
            Cookie {
                width: 22 * root.u; height: width; lobes: 4; depth: 0.1; fill: root.accentSoft
                anchors.verticalCenter: parent.verticalCenter
                SequentialAnimation on opacity {
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.35; duration: 1400; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1; duration: 1400; easing.type: Easing.InOutSine }
                }
            }
            Text { text: root.tr("Press a key or click"); color: root.inkMuted; font.family: root.textFont; font.pixelSize: 22 * root.u; anchors.verticalCenter: parent.verticalCenter }
        }
    }

    // ---- asking: picture, name, password --------------------------------------------------------
    Column {
        id: card
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 30 * root.u * (1 - root.a)
        width: 480 * root.u
        opacity: root.a
        visible: opacity > 0
        enabled: root.asking
        spacing: 22 * root.u

        // The picture in a turning cookie, ringed by a slower one.
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 240 * root.u; height: 240 * root.u
            Cookie {
                anchors.fill: parent
                lobes: 12; depth: 0.05
                fill: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.22)
                RotationAnimation on rotation { from: 0; to: -360; duration: 60000; loops: Animation.Infinite }
            }
            Item {
                id: face
                anchors.centerIn: parent
                width: 196 * root.u; height: 196 * root.u
                RotationAnimation on rotation { from: 0; to: 360; duration: root.busy ? 2400 : 30000; loops: Animation.Infinite }
                Cookie { id: faceMask; anchors.fill: parent; lobes: 9; fill: "white"; visible: false; layer.enabled: true }
                Rectangle {
                    id: faceFill
                    anchors.fill: parent
                    color: root.accent
                    visible: false
                    layer.enabled: true
                    Image {
                        id: picture
                        anchors.fill: parent
                        rotation: -face.rotation
                        source: root.current && root.current.icon ? root.current.icon : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                    Text {
                        visible: picture.status !== Image.Ready
                        anchors.centerIn: parent
                        rotation: -face.rotation
                        text: root.current ? root.current.shown.charAt(0).toUpperCase() : "?"
                        color: "#ffffff"
                        font.family: root.textFont
                        font.pixelSize: 88 * root.u
                        font.weight: Font.Black
                    }
                }
                MultiEffect {
                    anchors.fill: parent
                    source: faceFill
                    maskEnabled: true
                    maskSource: faceMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.current ? root.current.shown : root.tr("Who is there?")
            color: root.ink
            font.family: root.textFont; font.pixelSize: 40 * root.u; font.weight: Font.Bold
        }

        // A name to type, when nobody is listed or "someone else" was chosen.
        Field {
            id: name
            width: parent.width
            visible: root.who < 0
            hint: root.tr("Name")
            onAccepted: pass.grab()
        }

        Item {
            id: shaker
            width: parent.width
            height: pass.height
            Field {
                id: pass
                x: 0
                width: parent.width
                hint: root.tr("Password")
                echoMode: reveal.on ? TextInput.Normal : TextInput.Password
                rightRoom: 104 * root.u
                onAccepted: root.login()

                // Show or hide what was typed.
                Item {
                    id: reveal
                    property bool on: false
                    anchors.right: go.right; anchors.rightMargin: go.width + 14 * root.u
                    anchors.verticalCenter: parent.verticalCenter
                    width: 40 * root.u; height: 40 * root.u
                    Glyph { anchors.centerIn: parent; text: reveal.on ? "visibility_off" : "visibility"; font.pixelSize: 22 * root.u; color: eye.containsMouse ? root.ink : root.inkMuted }
                    MouseArea { id: eye; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { reveal.on = !reveal.on; pass.grab() } }
                }
                // Sign in: an arrow that turns into a spinning cookie while busy.
                Rectangle {
                    id: go
                    anchors.right: parent.right; anchors.rightMargin: 8 * root.u
                    anchors.verticalCenter: parent.verticalCenter
                    width: 56 * root.u; height: 56 * root.u
                    radius: (goTap.pressed ? 12 : 18) * root.u
                    color: root.accent
                    Accessible.role: Accessible.Button
                    Accessible.name: root.tr("Sign in")
                    Behavior on radius { NumberAnimation { duration: 160 } }
                    Glyph { anchors.centerIn: parent; visible: !root.busy; text: "arrow_forward"; color: "#ffffff"; font.pixelSize: 26 * root.u }
                    Cookie {
                        anchors.centerIn: parent
                        visible: root.busy
                        width: 24 * root.u; height: 24 * root.u
                        lobes: 6; depth: 0.16
                        fill: "#ffffff"
                        RotationAnimation on rotation { running: root.busy; from: 0; to: 360; duration: 900; loops: Animation.Infinite }
                    }
                    MouseArea { id: goTap; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.login() }
                }
            }
            SequentialAnimation {
                id: shake
                NumberAnimation { target: pass; property: "x"; to: -14 * root.u; duration: 50 }
                NumberAnimation { target: pass; property: "x"; to: 12 * root.u; duration: 70 }
                NumberAnimation { target: pass; property: "x"; to: -8 * root.u; duration: 70 }
                NumberAnimation { target: pass; property: "x"; to: 5 * root.u; duration: 70 }
                NumberAnimation { target: pass; property: "x"; to: 0; duration: 60 }
            }
        }

        // Caps lock, wrong password, signing in.
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8 * root.u
            height: 24 * root.u
            readonly property string line: root.note.length > 0 ? root.note
                : (root.busy ? root.tr("Signing in…") : (keyboard.capsLock ? root.tr("Caps Lock is on") : ""))
            visible: line.length > 0
            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                text: root.wrong ? "error" : (root.busy ? "hourglass_top" : "keyboard_capslock")
                font.pixelSize: 18 * root.u
                color: root.wrong ? root.bad : root.inkMuted
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: parent.line
                color: root.wrong ? root.bad : root.inkMuted
                font.family: root.textFont; font.pixelSize: 16 * root.u; font.weight: Font.DemiBold
            }
        }

        // Others on this computer, and someone not listed.
        Row {
            id: others
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 10 * root.u
            readonly property var hues: ["#5ed3dc", "#e8a0bf", "#f2c46d", "#c3b1ff"]
            Repeater {
                model: userModel
                Pill {
                    id: other
                    required property string name
                    required property string realName
                    required property string icon
                    required property int index
                    visible: index !== root.who
                    height: 44 * root.u
                    label: realName.length > 0 ? realName : name
                    initial: label.charAt(0).toUpperCase()
                    dot: others.hues[index % others.hues.length]
                    onClicked: { root.who = other.index; pass.text = ""; pass.grab() }
                }
            }
            Pill {
                visible: root.who >= 0
                height: 44 * root.u
                glyph: "person_add"
                label: root.tr("Someone else")
                onClicked: { root.who = -1; name.grab() }
            }
        }
    }

    component Menu: Rectangle {
        id: menuBox
        property var entries: []        // [{ text, chosen }]
        signal picked(int index)
        width: Math.max(220 * root.u, list.implicitWidth + 16 * root.u)
        height: list.implicitHeight + 16 * root.u
        radius: 24 * root.u
        color: Qt.rgba(0.13, 0.12, 0.17, 0.92)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.08)
        Column {
            id: list
            x: 8 * root.u
            y: 8 * root.u
            spacing: 2 * root.u
            Repeater {
                model: menuBox.entries
                Rectangle {
                    id: entry
                    required property var modelData
                    required property int index
                    width: Math.max(204 * root.u, entryText.implicitWidth + 60 * root.u)
                    height: 44 * root.u
                    radius: 16 * root.u
                    color: modelData.chosen ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.3) : (hover.containsMouse ? root.glassHigh : "transparent")
                    Text { font.family: root.textFont; id: entryText; x: 16 * root.u; anchors.verticalCenter: parent.verticalCenter; text: entry.modelData.text; color: root.ink; font.pixelSize: 15 * root.u; font.weight: entry.modelData.chosen ? Font.Bold : Font.Normal }
                    Glyph { visible: entry.modelData.chosen; anchors.right: parent.right; anchors.rightMargin: 14 * root.u; anchors.verticalCenter: parent.verticalCenter; text: "check"; font.pixelSize: 18 * root.u; color: root.accent }
                    MouseArea { id: hover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { menuBox.picked(entry.index); root.menu = ""; root.wake() } }
                }
            }
        }
    }
    Menu {
        visible: root.menu === "session"
        x: leftCorner.x
        anchors.bottom: leftCorner.top
        anchors.bottomMargin: 10 * root.u
        entries: {
            const list = []
            for (let i = 0; i < sessions.count; i++) list.push({ text: sessions.itemAt(i).name, chosen: i === root.session })
            return list
        }
        onPicked: i => root.session = i
    }
    Menu {
        visible: root.menu === "layout"
        x: leftCorner.x + layoutChip.x
        anchors.bottom: leftCorner.top
        anchors.bottomMargin: 10 * root.u
        entries: {
            const list = []
            for (let i = 0; i < keyboard.layouts.length; i++) list.push({ text: keyboard.layouts[i].longName, chosen: i === keyboard.currentLayout })
            return list
        }
        onPicked: i => keyboard.currentLayout = i
    }

    // ---- input --------------------------------------------------------------------------------
    // Any key or click while resting wakes the screen; typed characters go straight in.
    MouseArea {
        anchors.fill: parent
        z: -1
        onClicked: { root.menu = ""; root.wake() }
    }
    focus: true
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) { root.menu = ""; if (pass.text.length === 0) root.asking = false; event.accepted = true; return }
        const typed = event.text
        const wasResting = !root.asking
        root.wake()
        // The first key while resting is already the start of the password.
        if (wasResting && root.who >= 0 && typed.length === 1 && typed >= " ") pass.text += typed
        event.accepted = true
    }
}
