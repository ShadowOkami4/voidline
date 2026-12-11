import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import SddmComponents 2.0

// Voidline login screen for SDDM (Qt 6). Self-contained: it cannot use the
// shell's files, so the colours, shapes and motion it needs live here.
//
// Two moments: resting (the time large over the wallpaper) and asking (the
// wallpaper blurs, your picture in a turning cookie shape, the password).
// Any key or click goes from resting to asking; a minute without input goes
// back.
Rectangle {
    id: root
    width: 1920
    height: 1080
    color: "#0B0A10"

    // ---- look ---------------------------------------------------------------------
    readonly property color accent: config.accent || "#8E6BFF"
    readonly property color accentInk: "#17122B"
    readonly property color ink: "#F2EEF9"
    readonly property color inkMuted: "#B9B2C8"
    readonly property color glass: Qt.rgba(0.11, 0.10, 0.14, 0.62)
    readonly property color glassHigh: Qt.rgba(0.20, 0.18, 0.25, 0.75)
    readonly property color bad: "#FFB4AB"
    readonly property string iconFont: "Material Symbols Rounded"
    readonly property bool clock24: config.clock24h !== "false"
    readonly property real u: Math.max(0.7, Math.min(width / 1920, height / 1080))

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
            root.note = "That password did not work"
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
    readonly property string sessionName: sessions.count > 0 && sessions.itemAt(session) ? sessions.itemAt(session).name : "Session"
    readonly property var current: who >= 0 && users.count > 0 ? users.itemAt(who) : null
    Component.onCompleted: {
        for (let i = 0; i < users.count; i++)
            if (users.itemAt(i).name === userModel.lastUser) who = i
        if (users.count === 0) who = -1
    }

    // ---- background: its own, not a wallpaper -----------------------------------------------
    // Soft colour clouds drifting slowly over the dark, and big faint cookies
    // turning in the corners. Set background= in theme.conf to use a picture.
    readonly property bool ownBackground: !config.background || config.background.length === 0

    // A soft round cloud of one colour.
    component Cloud: Shape {
        id: cloud
        property color tint: root.accent
        property real size: 800
        property real fromX: 0
        property real toX: 0
        property real fromY: 0
        property real toY: 0
        property int period: 24000
        width: size
        height: size
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: cloud.size / 2; centerY: cloud.size / 2; centerRadius: cloud.size / 2
                focalX: cloud.size / 2; focalY: cloud.size / 2
                GradientStop { position: 0.0; color: Qt.rgba(cloud.tint.r, cloud.tint.g, cloud.tint.b, 0.55) }
                GradientStop { position: 0.45; color: Qt.rgba(cloud.tint.r, cloud.tint.g, cloud.tint.b, 0.22) }
                GradientStop { position: 1.0; color: Qt.rgba(cloud.tint.r, cloud.tint.g, cloud.tint.b, 0) }
            }
            PathAngleArc { centerX: cloud.size / 2; centerY: cloud.size / 2; radiusX: cloud.size / 2; radiusY: cloud.size / 2; startAngle: 0; sweepAngle: 360 }
        }
        SequentialAnimation on x {
            loops: Animation.Infinite
            NumberAnimation { from: cloud.fromX; to: cloud.toX; duration: cloud.period; easing.type: Easing.InOutSine }
            NumberAnimation { from: cloud.toX; to: cloud.fromX; duration: cloud.period; easing.type: Easing.InOutSine }
        }
        SequentialAnimation on y {
            loops: Animation.Infinite
            NumberAnimation { from: cloud.fromY; to: cloud.toY; duration: cloud.period * 1.3; easing.type: Easing.InOutSine }
            NumberAnimation { from: cloud.toY; to: cloud.fromY; duration: cloud.period * 1.3; easing.type: Easing.InOutSine }
        }
    }

    Item {
        id: scene
        anchors.fill: parent
        visible: false
        readonly property real w: width
        readonly property real h: height
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#15101F" }
                GradientStop { position: 0.55; color: "#0C0A12" }
                GradientStop { position: 1.0; color: "#060509" }
            }
        }
        Cloud { tint: "#8E6BFF"; size: scene.h * 1.1; fromX: -scene.w * 0.2; toX: scene.w * 0.15; fromY: -scene.h * 0.35; toY: -scene.h * 0.1; period: 26000 }
        Cloud { tint: "#F08CC0"; size: scene.h * 0.8; fromX: scene.w * 0.65; toX: scene.w * 0.5; fromY: -scene.h * 0.25; toY: scene.h * 0.05; period: 31000 }
        Cloud { tint: "#4FD1DC"; size: scene.h * 0.75; fromX: scene.w * 0.55; toX: scene.w * 0.75; fromY: scene.h * 0.55; toY: scene.h * 0.4; period: 23000 }
        Cloud { tint: "#5B43C9"; size: scene.h * 1.0; fromX: -scene.w * 0.1; toX: scene.w * 0.1; fromY: scene.h * 0.45; toY: scene.h * 0.6; period: 29000 }
        // Big faint cookies, half out of the screen.
        Cookie {
            x: -scene.h * 0.25; y: scene.h * 0.55; width: scene.h * 0.8; height: width
            lobes: 9; depth: 0.05; fill: Qt.rgba(1, 1, 1, 0.035)
            RotationAnimation on rotation { from: 0; to: 360; duration: 180000; loops: Animation.Infinite }
        }
        Cookie {
            x: scene.w - scene.h * 0.45; y: -scene.h * 0.2; width: scene.h * 0.65; height: width
            lobes: 6; depth: 0.09; fill: Qt.rgba(1, 1, 1, 0.03)
            RotationAnimation on rotation { from: 360; to: 0; duration: 150000; loops: Animation.Infinite }
        }
        Cookie {
            x: scene.w * 0.62; y: scene.h * 0.78; width: scene.h * 0.32; height: width
            lobes: 4; depth: 0.12; fill: Qt.rgba(1, 1, 1, 0.025)
            RotationAnimation on rotation { from: 0; to: 360; duration: 120000; loops: Animation.Infinite }
        }
    }
    Image {
        id: wall
        anchors.fill: parent
        source: root.ownBackground ? "" : config.background
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
    }
    MultiEffect {
        anchors.fill: parent
        source: root.ownBackground ? scene : wall
        blurEnabled: true
        blurMax: 64
        blur: root.asking ? 1 : (root.ownBackground ? 0.35 : 0)
        saturation: root.asking ? -0.1 : 0
        brightness: root.asking ? (root.ownBackground ? -0.04 : -0.18) : -0.04
        scale: root.asking ? 1.06 : 1.0
        Behavior on blur { NumberAnimation { duration: 600; easing.type: Easing.BezierSpline; easing.bezierCurve: root.curve } }
        Behavior on brightness { NumberAnimation { duration: 600 } }
        Behavior on scale { NumberAnimation { duration: 900; easing.type: Easing.BezierSpline; easing.bezierCurve: root.curve } }
    }
    // A soft shade from the bottom so text always reads.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0.04, 0.035, 0.06, 0.15) }
            GradientStop { position: 0.6; color: Qt.rgba(0.04, 0.035, 0.06, 0.25) }
            GradientStop { position: 1.0; color: Qt.rgba(0.04, 0.035, 0.06, 0.75) }
        }
    }

    // ---- shapes -------------------------------------------------------------------------
    // A cookie: a circle with soft lobes, like the shell's shapes.
    component Cookie: Shape {
        id: cookie
        property int lobes: 9
        property real depth: 0.06
        property color fill: root.accent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: cookie.fill
            strokeColor: "transparent"
            PathPolyline {
                path: {
                    const pts = [], n = 120, r = Math.min(cookie.width, cookie.height) / 2
                    for (let i = 0; i <= n; i++) {
                        const a = 2 * Math.PI * i / n
                        const k = r * (1 - cookie.depth + cookie.depth * Math.cos(cookie.lobes * a))
                        pts.push(Qt.point(cookie.width / 2 + k * Math.cos(a), cookie.height / 2 + k * Math.sin(a)))
                    }
                    return pts
                }
            }
        }
    }

    component Glyph: Text {
        color: root.ink
        font.family: root.iconFont
        font.pixelSize: 22 * root.u
    }

    // A round button with an icon; `label` shows beside it when set.
    component Chip: Rectangle {
        id: chip
        property string glyph: ""
        property string label: ""
        property string tip: ""
        property bool on: false
        signal clicked()
        width: Math.max(height, row.implicitWidth + 32 * root.u)
        height: 48 * root.u
        radius: tap.pressed ? 14 * root.u : height / 2
        color: on ? root.accent : (tap.containsMouse ? root.glassHigh : root.glass)
        border.width: activeFocus ? 2 : 0
        border.color: root.accent
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: label || tip
        Keys.onReturnPressed: clicked()
        Keys.onSpacePressed: clicked()
        Behavior on radius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 160 } }
        Row {
            id: row
            anchors.centerIn: parent
            spacing: 8 * root.u
            Glyph { anchors.verticalCenter: parent.verticalCenter; text: chip.glyph; font.pixelSize: 21 * root.u; color: chip.on ? root.accentInk : root.ink }
            Text { visible: chip.label.length > 0; anchors.verticalCenter: parent.verticalCenter; text: chip.label; color: chip.on ? root.accentInk : root.ink; font.pixelSize: 15 * root.u; font.weight: Font.DemiBold }
        }
        // The tip floats above on hover.
        Rectangle {
            visible: tap.containsMouse && chip.tip.length > 0
            anchors.bottom: parent.top
            anchors.bottomMargin: 8 * root.u
            anchors.horizontalCenter: parent.horizontalCenter
            width: tipText.implicitWidth + 20 * root.u
            height: 30 * root.u
            radius: height / 2
            color: root.glassHigh
            Text { id: tipText; anchors.centerIn: parent; text: chip.tip; color: root.ink; font.pixelSize: 13 * root.u }
        }
        MouseArea { id: tap; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.wake(); chip.clicked() } }
    }

    // A text field as a pill that tightens its corners while focused.
    component Field: Rectangle {
        id: box
        property alias text: input.text
        property alias echoMode: input.echoMode
        property alias input: input
        property string hint: ""
        property string glyph: ""
        property real rightRoom: 0
        signal accepted()
        function grab() { input.forceActiveFocus() }
        height: 60 * root.u
        radius: input.activeFocus ? 20 * root.u : height / 2
        color: root.glass
        border.width: 2
        border.color: root.wrong ? root.bad : (input.activeFocus ? root.accent : Qt.rgba(1, 1, 1, 0.08))
        Behavior on radius { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on border.color { ColorAnimation { duration: 160 } }
        Glyph {
            id: mark
            x: 22 * root.u
            anchors.verticalCenter: parent.verticalCenter
            text: box.glyph
            color: input.activeFocus ? root.accent : root.inkMuted
        }
        TextInput {
            id: input
            anchors.left: mark.right
            anchors.leftMargin: 14 * root.u
            anchors.right: parent.right
            anchors.rightMargin: 20 * root.u + box.rightRoom
            anchors.verticalCenter: parent.verticalCenter
            color: root.ink
            selectionColor: root.accent
            selectedTextColor: root.accentInk
            passwordCharacter: "●"
            font.pixelSize: (echoMode === TextInput.Password && text.length > 0 ? 14 : 17) * root.u
            font.letterSpacing: echoMode === TextInput.Password && text.length > 0 ? 3 * root.u : 0
            clip: true
            Accessible.name: box.hint
            onAccepted: box.accepted()
            onTextChanged: { root.wrong = false; idle.restart() }
            Text {
                visible: input.text.length === 0
                anchors.verticalCenter: parent.verticalCenter
                text: box.hint
                color: root.inkMuted
                font.pixelSize: 17 * root.u
            }
        }
    }

    // ---- resting: the time, large -----------------------------------------------------------
    Column {
        id: big
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.asking ? 56 * root.u : parent.height * 0.1
        scale: root.asking ? 0.36 : 1
        transformOrigin: Item.Top
        spacing: -4 * root.u
        Behavior on y { NumberAnimation { duration: 650; easing.type: Easing.BezierSpline; easing.bezierCurve: root.curve } }
        Behavior on scale { NumberAnimation { duration: 650; easing.type: Easing.BezierSpline; easing.bezierCurve: root.curve } }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(root.now, "dddd, d MMMM")
            color: root.ink
            opacity: root.asking ? 0 : 0.92
            font.pixelSize: 30 * root.u
            font.weight: Font.DemiBold
            Behavior on opacity { NumberAnimation { duration: 300 } }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(root.now, root.clock24 ? "HH:mm" : "h:mm")
            color: root.ink
            font.pixelSize: 210 * root.u
            font.weight: Font.Black
            font.letterSpacing: -8 * root.u
            style: Text.Raised
            styleColor: Qt.rgba(0, 0, 0, 0.18)
        }
    }

    // A breathing hint at the bottom while resting.
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 110 * root.u
        spacing: 4 * root.u
        opacity: root.asking ? 0 : 1
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 250 } }
        Glyph {
            id: chevron
            anchors.horizontalCenter: parent.horizontalCenter
            text: "keyboard_arrow_up"
            font.pixelSize: 30 * root.u
            SequentialAnimation on y {
                loops: Animation.Infinite
                NumberAnimation { from: 0; to: -8 * root.u; duration: 900; easing.type: Easing.InOutSine }
                NumberAnimation { from: -8 * root.u; to: 0; duration: 900; easing.type: Easing.InOutSine }
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Press a key or click to sign in"
            color: root.inkMuted
            font.pixelSize: 16 * root.u
            font.weight: Font.Medium
        }
    }

    // ---- asking: picture, name, password --------------------------------------------------------
    Item {
        id: card
        anchors.horizontalCenter: parent.horizontalCenter
        width: 440 * root.u
        height: stack.implicitHeight
        y: parent.height * 0.5 - 190 * root.u + (root.asking ? 0 : 60 * root.u)
        opacity: root.asking ? 1 : 0
        visible: root.asking || opacity > 0
        enabled: root.asking
        Behavior on y { NumberAnimation { duration: 650; easing.type: Easing.BezierSpline; easing.bezierCurve: root.curve } }
        Behavior on opacity { NumberAnimation { duration: 400 } }

        Column {
            id: stack
            width: parent.width
            spacing: 0

            // The picture in a turning cookie, ringed by a second, slower one.
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 168 * root.u
                height: 168 * root.u
                // A soft halo of light behind the picture.
                Cloud {
                    tint: root.accent
                    size: 620 * root.u
                    fromX: (168 * root.u - size) / 2; toX: fromX
                    fromY: (168 * root.u - size) / 2; toY: fromY
                    opacity: 0.7
                }
                Cookie {
                    anchors.fill: parent
                    lobes: 9
                    depth: 0.05
                    fill: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.35)
                    RotationAnimation on rotation { from: 0; to: 360; duration: 60000; loops: Animation.Infinite }
                }
                Item {
                    id: face
                    anchors.centerIn: parent
                    width: 148 * root.u
                    height: 148 * root.u
                    RotationAnimation on rotation { from: 0; to: -360; duration: root.busy ? 2400 : 40000; loops: Animation.Infinite }
                    Cookie { id: faceMask; anchors.fill: parent; lobes: 9; depth: 0.06; fill: "white"; visible: false; layer.enabled: true }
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
                            color: root.accentInk
                            font.pixelSize: 64 * root.u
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

            Item { width: 1; height: 18 * root.u }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.current ? root.current.shown : "Who is there?"
                color: root.ink
                font.pixelSize: 30 * root.u
                font.weight: Font.Bold
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: root.current !== null
                text: root.current ? root.current.name + (sddm.hostName ? "@" + sddm.hostName : "") : ""
                color: root.inkMuted
                font.pixelSize: 15 * root.u
            }
            Item { width: 1; height: 26 * root.u }

            // A name to type, when nobody is listed or "someone else" was chosen.
            Field {
                id: name
                width: parent.width
                visible: root.who < 0
                glyph: "person"
                hint: "Name"
                onAccepted: pass.grab()
            }
            Item { width: 1; height: 10 * root.u; visible: name.visible }

            Item {
                id: shaker
                width: parent.width
                height: pass.height
                Field {
                    id: pass
                    x: 0
                    width: parent.width
                    glyph: "lock"
                    hint: "Password"
                    echoMode: reveal.on ? TextInput.Normal : TextInput.Password
                    rightRoom: 96 * root.u
                    onAccepted: root.login()

                    // Show or hide what was typed.
                    Rectangle {
                        id: reveal
                        property bool on: false
                        anchors.right: go.left
                        anchors.rightMargin: 4 * root.u
                        anchors.verticalCenter: parent.verticalCenter
                        width: 42 * root.u
                        height: 42 * root.u
                        radius: width / 2
                        color: eye.containsMouse ? root.glassHigh : "transparent"
                        visible: pass.text.length > 0
                        Glyph { anchors.centerIn: parent; text: reveal.on ? "visibility_off" : "visibility"; font.pixelSize: 20 * root.u; color: root.inkMuted }
                        MouseArea { id: eye; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { reveal.on = !reveal.on; pass.grab() } }
                    }
                    // Sign in: an arrow that turns into a spinning cookie while busy.
                    Rectangle {
                        id: go
                        anchors.right: parent.right
                        anchors.rightMargin: 7 * root.u
                        anchors.verticalCenter: parent.verticalCenter
                        width: 46 * root.u
                        height: 46 * root.u
                        radius: goTap.pressed ? 14 * root.u : width / 2
                        color: root.accent
                        Accessible.role: Accessible.Button
                        Accessible.name: "Sign in"
                        Behavior on radius { NumberAnimation { duration: 160 } }
                        Glyph { anchors.centerIn: parent; visible: !root.busy; text: "arrow_forward"; color: root.accentInk; font.pixelSize: 24 * root.u }
                        Cookie {
                            anchors.centerIn: parent
                            visible: root.busy
                            width: 22 * root.u
                            height: 22 * root.u
                            lobes: 6
                            depth: 0.16
                            fill: root.accentInk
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
            Item { width: 1; height: 14 * root.u }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 8 * root.u
                height: 24 * root.u
                readonly property string line: root.note.length > 0 ? root.note
                    : (root.busy ? "Signing in…" : (keyboard.capsLock ? "Caps Lock is on" : ""))
                opacity: line.length > 0 ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 200 } }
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
                    font.pixelSize: 15 * root.u
                    font.weight: Font.DemiBold
                }
            }

            // Other people on this computer, as small faces.
            Item { width: 1; height: 26 * root.u; visible: others.visible }
            Row {
                id: others
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 10 * root.u
                visible: users.count > 1
                Repeater {
                    model: userModel
                    Rectangle {
                        id: other
                        required property string name
                        required property string realName
                        required property string icon
                        required property int index
                        width: 48 * root.u
                        height: 48 * root.u
                        radius: width / 2
                        color: root.who === index ? root.accent : root.glass
                        border.width: root.who === index ? 2 : 0
                        border.color: root.ink
                        clip: true
                        Accessible.role: Accessible.Button
                        Accessible.name: realName || name
                        Image { anchors.fill: parent; anchors.margins: 3; source: other.icon; fillMode: Image.PreserveAspectCrop; visible: status === Image.Ready }
                        Text { anchors.centerIn: parent; text: (other.realName || other.name).charAt(0).toUpperCase(); color: root.ink; font.weight: Font.Bold; font.pixelSize: 18 * root.u }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.who = other.index; pass.text = ""; root.wake() } }
                    }
                }
                Chip { glyph: "person_add"; tip: "Someone else"; on: root.who < 0; onClicked: { root.who = -1; name.grab() } }
            }
        }
    }

    // ---- corners ------------------------------------------------------------------------------
    // Top left: the Voidline mark.
    Row {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.margins: 36 * root.u
        spacing: 10 * root.u
        Cookie { width: 22 * root.u; height: 22 * root.u; lobes: 8; depth: 0.1; anchors.verticalCenter: parent.verticalCenter
            RotationAnimation on rotation { from: 0; to: 360; duration: 30000; loops: Animation.Infinite } }
        Text { anchors.verticalCenter: parent.verticalCenter; text: "VOIDLINE"; color: root.ink; opacity: 0.8; font.pixelSize: 14 * root.u; font.weight: Font.Bold; font.letterSpacing: 4 * root.u }
    }

    // Bottom left: session and keyboard layout, each folding out a list upwards.
    Row {
        id: leftCorner
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 36 * root.u
        spacing: 8 * root.u
        Chip {
            id: sessionChip
            glyph: "desktop_windows"
            label: root.sessionName
            tip: "Session"
            on: root.menu === "session"
            onClicked: root.menu = root.menu === "session" ? "" : "session"
        }
        Chip {
            id: layoutChip
            visible: keyboard.layouts.length > 1
            glyph: "keyboard"
            label: keyboard.layouts.length > 0 && keyboard.layouts[keyboard.currentLayout] ? keyboard.layouts[keyboard.currentLayout].shortName.toUpperCase() : ""
            tip: "Keyboard layout"
            on: root.menu === "layout"
            onClicked: root.menu = root.menu === "layout" ? "" : "layout"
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
                    Text { id: entryText; x: 16 * root.u; anchors.verticalCenter: parent.verticalCenter; text: entry.modelData.text; color: root.ink; font.pixelSize: 15 * root.u; font.weight: entry.modelData.chosen ? Font.Bold : Font.Normal }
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

    // Bottom right: sleep, restart, shut down.
    Row {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 36 * root.u
        spacing: 8 * root.u
        Chip { visible: sddm.canSuspend; glyph: "bedtime"; tip: "Sleep"; onClicked: sddm.suspend() }
        Chip { visible: sddm.canReboot; glyph: "restart_alt"; tip: "Restart"; onClicked: sddm.reboot() }
        Chip { visible: sddm.canPowerOff; glyph: "power_settings_new"; tip: "Shut down"; onClicked: sddm.powerOff() }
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
