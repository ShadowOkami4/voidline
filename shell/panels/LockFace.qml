import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import QtQuick
import qs.applets
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Everything you see on the lock screen of one screen: the wallpaper
// playing, the cards (the desktop's widgets, placed freely, Widgets.lock)
// and the lock with the password field (Widgets.lockField), which the
// cards keep out of. Shown by the real lock and by its preview (both pass
// `ctl`, the LockScreen with the password check), and by the editor in
// Settings (`editing`): there nothing can be typed, the picture stays
// still, and the cards and the field can be dragged and picked.
Item {
    id: view

    // The LockScreen (busy, wrong, note, caps, leaving, submit()); null in
    // the editor.
    property var ctl: null
    property var screenRef: null
    property bool editing: false
    // The editor: the card picked (or "unlock" for the field).
    property string selected: ""
    signal picked(string id)

    readonly property bool busy: !!ctl && ctl.busy
    readonly property bool wrong: !!ctl && ctl.wrong
    readonly property bool leaving: !!ctl && ctl.leaving
    readonly property string note: ctl ? ctl.note : ""
    readonly property bool caps: !!ctl && ctl.caps
    readonly property string screenName: screenRef ? screenRef.name : ""
    readonly property bool main: !!Shell.mainScreen ? Shell.mainScreen.name === screenName : true
    readonly property real edge: 40

    // Locking: the picture settles, then the cards, the lock and the
    // field arrive one after the other. The editor shows the end of it.
    property real enter: editing ? 1 : 0
    NumberAnimation on enter { running: !view.editing; from: 0; to: 1; duration: Math.max(1, 1100 * Motion.scale) }
    function at(step) {
        const t = Math.max(0, Math.min(1, (enter - step * 0.09) / 0.45))
        return 1 - Math.pow(1 - t, 3)
    }
    Connections {
        target: view.ctl
        enabled: !!view.ctl
        function onWrongChanged() { if (view.ctl.wrong) shake.restart() }
    }
    function focusField() { if (!view.editing) secret.forceActiveFocus() }

    // The screen the pointer is on (the field can follow it): first where
    // the compositor had focus, then wherever the pointer moves.
    readonly property string pointerScreen: Shell.lockPointer || Shell.focusedOutput || (Shell.mainScreen ? Shell.mainScreen.name : "")
    HoverHandler {
        enabled: !view.editing
        onHoveredChanged: if (hovered) Shell.lockPointer = view.screenName
        onPointChanged: if (hovered && Shell.lockPointer !== view.screenName) Shell.lockPointer = view.screenName
    }
    Component.onDestruction: if (!view.editing) Shell.lockPointer = ""

    // Who is locked out, for the "user" look: the full name and the picture.
    property string person: Quickshell.env("USER") || ""
    property string picture: ""
    Process {
        running: true
        command: ["sh", "-c", 'n=$(getent passwd "$USER" | cut -d: -f5 | cut -d, -f1); echo "name=${n:-$USER}"; for p in "$HOME/.face" "/var/lib/AccountsService/icons/$USER"; do [ -s "$p" ] && { echo "picture=$p"; break; }; done; true']
        stdout: StdioCollector {
            onStreamFinished: {
                for (const line of text.split("\n")) {
                    if (line.startsWith("name=")) view.person = line.slice(5)
                    else if (line.startsWith("picture=")) view.picture = line.slice(8)
                }
            }
        }
    }

    // The wallpaper, playing here: a video or live wallpaper runs in this
    // surface (the desktop's copy rests while locked); a Wallpaper Engine
    // scene is another program's window under the lock, so its renderer
    // hands over frames (about 25 a second) that are shown here, over the
    // scene's picture. The editor shows the still picture.
    Item {
        id: wall
        anchors.fill: parent
        opacity: view.at(0)
        scale: 1.12 - 0.12 * view.at(0) + (view.leaving ? 0.06 : 0)
        Behavior on scale { enabled: view.leaving; Spring { duration: Motion.spatialSlow } }
        readonly property string name: view.screenName
        readonly property bool frames: !view.editing && EngineRenderer.meant(name) && EngineRenderer.shows(name) && EngineRenderer.framesOn
        property bool ready: false
        onFramesChanged: { if (!view.editing) EngineGlass.setCopy(name, frames ? 2 : 0, "lock"); if (!frames) ready = false; else settle.restart() }
        Timer { id: settle; interval: 500; onTriggered: wall.ready = wall.frames }
        Component.onCompleted: { if (!view.editing) { EngineGlass.setCopy(name, frames ? 2 : 0, "lock"); if (frames) settle.restart() } }
        Component.onDestruction: if (!view.editing) EngineGlass.setCopy(name, 0, "lock")

        WallpaperView {
            readonly property var place: Config.fitFor(wall.name)
            anchors.fill: parent
            still: Config.wallpaper.length > 0 && view.screenRef ? Config.wallpaperFor(view.screenRef) : ""
            video: view.screenRef && !view.editing ? Config.videoFor(view.screenRef) : ""
            fit: place.fit
            align: place.align
            visible: liveScene.status !== Loader.Ready
        }
        Image {
            id: sceneFrame
            anchors.fill: parent
            property int tick: 0
            // The previous frame stays while the next one loads.
            // Asked for first: the renderer needs a moment to write the first one.
            visible: wall.ready && (status === Image.Ready || (status === Image.Loading && implicitWidth > 0))
            source: wall.ready ? "file://" + EngineRenderer.framePath(wall.name) + "?" + tick : ""
            fillMode: Image.PreserveAspectCrop
            cache: false
            asynchronous: true
            retainWhileLoading: true
            // As often as asked; 0 = every frame the screen draws.
            Timer { interval: Math.max(4, Math.round(1000 / Math.max(1, Config.lockFps))); running: wall.ready && Config.lockFps > 0; repeat: true; onTriggered: sceneFrame.tick += 1 }
            FrameAnimation { running: wall.ready && Config.lockFps === 0; onTriggered: sceneFrame.tick += 1 }
        }
        // A live wallpaper plays here too, except in the editor.
        WallpaperScene {
            id: liveScene
            outputName: wall.name
            paused: false
            active: !view.editing && Config.liveId.length > 0 && Config.screenWallpaper(wall.name).length === 0
        }
    }
    // A soft shade over the wallpaper, darker towards the bottom.
    Rectangle {
        anchors.fill: parent
        opacity: view.leaving ? 0 : view.at(0)
        Behavior on opacity { enabled: view.leaving; Fade { duration: Motion.effectsSlow } }
        gradient: Gradient {
            GradientStop { position: 0; color: M3.Md.alpha(M3.Md.scrim, 0.2) }
            GradientStop { position: 0.55; color: M3.Md.alpha(M3.Md.scrim, 0.35) }
            GradientStop { position: 1; color: M3.Md.alpha(M3.Md.scrim, 0.7) }
        }
    }

    // Clicking anywhere brings the keyboard back to the password field;
    // in the editor it lets go of the picked card.
    MouseArea { anchors.fill: parent; onClicked: { if (view.editing) view.picked(""); else view.focusField() } }

    // ---- top left: the mark, and whether the wallpaper plays ----
    Row {
        id: topLeft
        x: view.edge; y: 36 - (1 - view.at(1)) * 20
        spacing: 12
        opacity: view.leaving ? 0 : view.at(1)
        LogoMark { size: 36; anchors.verticalCenter: parent.verticalCenter }
        Rectangle {
            readonly property bool moving: wall.frames || liveScene.status === Loader.Ready || (view.screenRef ? Config.videoFor(view.screenRef) : "").length > 0
            anchors.verticalCenter: parent.verticalCenter
            width: lb.implicitWidth + 24; height: 36; radius: 18
            color: M3.Md.alpha(M3.Md.surfaceContainerHigh, 0.8)
            Row {
                id: lb
                anchors.centerIn: parent
                spacing: 8
                M3.Icon { anchors.verticalCenter: parent.verticalCenter; name: parent.parent.moving ? "motion_photos_on" : "image"; size: 18; filled: true; color: M3.Md.primary }
                M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"
                    text: parent.parent.moving ? Lang.t("Wallpaper keeps playing") : Lang.t("Still picture") }
            }
        }
    }
    // ---- top right: what is on, as quiet icons ----
    Row {
        id: topRight
        anchors.right: parent.right; anchors.rightMargin: view.edge
        y: 36 - (1 - view.at(1)) * 20
        spacing: 8
        opacity: view.leaving ? 0 : view.at(1)
        Repeater {
            model: [
                { on: Network.available, icon: Network.icon },
                { on: Bt.on, icon: Bt.connected.length > 0 ? "bluetooth_connected" : "bluetooth" },
                { on: Audio.available, icon: Audio.icon },
                { on: Battery.available, icon: Battery.charging ? "battery_charging_full" : "battery_full", text: Battery.percent + "%" }
            ].filter(x => x.on)
            Rectangle {
                required property var modelData
                width: modelData.text ? bt.implicitWidth + 44 : 36; height: 36; radius: 18
                color: M3.Md.alpha(M3.Md.surfaceContainerHigh, 0.8)
                M3.Icon { x: parent.modelData.text ? 10 : (parent.width - width) / 2; anchors.verticalCenter: parent.verticalCenter
                    name: parent.modelData.icon; size: 18; filled: true; color: M3.Md.surfaceInk }
                M3.Txt { id: bt; visible: !!parent.modelData.text; x: 32; anchors.verticalCenter: parent.verticalCenter
                    role: "labelLarge"; text: parent.modelData.text || "" }
            }
        }
        Rectangle {
            visible: KeyLayout.several
            width: 52; height: 36; radius: 18
            color: M3.Md.alpha(M3.Md.surfaceContainerHigh, 0.8)
            M3.Txt { anchors.centerIn: parent; role: "labelLarge"; emphasized: true; text: KeyLayout.current }
            MouseArea { anchors.fill: parent; enabled: !view.editing; cursorShape: Qt.PointingHandCursor; onClicked: { KeyLayout.next(); view.focusField() } }
        }
    }

    // ---- the cards: the desktop's widgets, where they were put ----------------------------
    // They rise into place (y, not a transform: glass and the clock's soft
    // backdrop follow moves of x, y and scale).
    Item {
        width: view.width; height: view.height
        y: (1 - view.at(2)) * 30
        opacity: view.leaving ? 0 : view.at(2)
        scale: view.leaving ? 1.04 : 1
        Behavior on opacity { Fade {} }
        Behavior on scale { Spring {} }
    DesktopWidgets {
        id: cards
        set: "lock"
        editable: view.editing
        screenName: view.screenName
        main: view.main
        backdrop: wall
        live: !view.leaving
        // The field, and the quiet row along the top (where it ends up).
        keepClear: [field.here ? Qt.rect(field.x, field.y, field.width, field.height) : Qt.rect(0, 0, 0, 0),
            Qt.rect(topLeft.x, 36, topLeft.width, 36), Qt.rect(topRight.x, 36, topRight.width, 36)]
        selected: view.selected
        onPicked: id => view.picked(id)
        onTouched: view.focusField()
    }
    }

    // ---- the lock, the password field, what the check says -------------------------------
    // Its looks: "pill" (the lock beside a field), "dots" (no field: the
    // lock alone, a dot below it for every key), "line" (a quiet line),
    // "user" (the picture and name over a field), "shapes" (a shape for
    // every key) and "bare" (the dots, nothing else).
    // It shows on every screen, on the main one or where the pointer is;
    // a screen it does not show on still shows what is typed into it.
    Item {
        id: field
        readonly property var place: Widgets.lockField
        readonly property var opts: place && place.options ? place.options : ({})
        readonly property string look: ["pill", "dots", "line", "user", "shapes", "bare"].includes(opts.style) ? opts.style : "pill"
        readonly property string screens: ["all", "main", "mouse"].includes(opts.screens) ? opts.screens : "all"
        readonly property bool chosen: screens === "all" || (screens === "main" && view.main) || (screens === "mouse" && view.pointerScreen === view.screenName)
        // In the editor it shows on every screen, faint where it would not.
        readonly property bool here: view.editing || chosen || secret.text.length > 0
        // The looks without a field: what is typed shows as dots or shapes.
        readonly property bool keyed: look === "dots" || look === "shapes" || look === "bare"
        // Its contents line up with the side it holds on to.
        readonly property string side: place && place.a ? place.a[1] : "c"
        readonly property var spot: Widgets.placeOf(place, view.width, view.height, width, height, 16, view.height - 16)
        // Where what the check says goes, under the lock and the field.
        readonly property real below: look === "dots" || look === "shapes" ? 176 : look === "bare" ? 40 : look === "line" ? 72 : look === "user" ? 244 : 86
        readonly property real fieldY: look === "user" ? 158 : 0
        width: Math.min(look === "line" ? 420 : 560, view.width - 32)
        height: below + 52
        x: spot.x
        y: spot.y
        Behavior on x { enabled: !dragField.drag.active; Spring {} }
        Behavior on y { enabled: !dragField.drag.active; Spring {} }
        opacity: view.leaving || !here ? 0 : view.editing && !chosen ? 0.35 : 1
        scale: view.leaving ? 1.1 : 1
        Behavior on opacity { Fade {} }
        Behavior on scale { Spring {} }
        function lineUp(item) { return side === "l" ? 0 : side === "r" ? width - item.width : (width - item.width) / 2 }
        // A wrong password shakes the field (or the dots).
        property real shakeX: 0
        readonly property real rise: (1 - view.at(4)) * 36
        SequentialAnimation {
            id: shake
            NumberAnimation { target: field; property: "shakeX"; to: -14; duration: 50 }
            NumberAnimation { target: field; property: "shakeX"; to: 12; duration: 70 }
            NumberAnimation { target: field; property: "shakeX"; to: -8; duration: 70 }
            NumberAnimation { target: field; property: "shakeX"; to: 5; duration: 60 }
            NumberAnimation { target: field; property: "shakeX"; to: 0; duration: 60 }
        }

        // ---- pill: the lock, a cookie, beside the field
        Row {
            id: fieldRow
            visible: field.look === "pill" || field.look === "user"
            x: field.lineUp(this)
            y: field.fieldY
            spacing: 16
            // the lock: a cookie; it turns while the password is checked
            Item {
                visible: field.look === "pill"
                width: 72; height: 72
                anchors.verticalCenter: parent.verticalCenter
                opacity: view.at(3)
                scale: 0.3 + 0.7 * view.at(3)
                rotation: (view.at(3) - 1) * 120
                Blob {
                    id: cookie
                    anchors.fill: parent
                    lobes: 9
                    fill: view.wrong ? M3.Md.errorContainer : M3.Md.primaryContainer
                    RotationAnimation on rotation { running: view.busy && field.look === "pill"; loops: Animation.Infinite; from: cookie.rotation; to: cookie.rotation + 360; duration: 2400 }
                }
                M3.Icon {
                    anchors.centerIn: parent
                    name: view.leaving ? "lock_open" : "lock"
                    filled: true
                    size: 32
                    color: view.wrong ? M3.Md.errorContainerInk : M3.Md.primaryContainerInk
                }
            }
            Rectangle {
                id: pill
                width: field.look === "user" ? Math.min(420, field.width) : Math.min(460, field.width - 88); height: 72; radius: 36
                color: M3.Md.alpha(M3.Md.surfaceContainerHighest, 0.9)
                border.width: 2
                border.color: view.wrong ? M3.Md.error : (secret.activeFocus || view.editing ? M3.Md.primary : "transparent")
                Behavior on border.color { Tint {} }
                opacity: view.at(4)
                // Rises into place; a wrong password shakes it.
                transform: Translate { x: field.shakeX; y: field.rise }
                M3.Interactive {
                    anchors.right: parent.right; anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 56; height: 56
                    enabled: !view.editing && field.here
                    restRadius: M3.Md.cornerL; pressedRadius: 12
                    color: secret.text.length > 0 ? M3.Md.primary : M3.Md.surfaceContainerHigh
                    ink: secret.text.length > 0 ? M3.Md.primaryInk : M3.Md.surfaceVariantInk
                    onClicked: { secret.go(); view.focusField() }
                    M3.Icon { anchors.centerIn: parent; name: "arrow_forward"; size: 26
                        color: secret.text.length > 0 ? M3.Md.primaryInk : M3.Md.surfaceVariantInk }
                }
            }
        }

        // ---- user: the picture (or a shape) and the name over the field
        Item {
            visible: field.look === "user"
            width: field.width; height: 150
            Item {
                id: face
                width: 112; height: 112
                x: field.lineUp(this)
                opacity: view.at(3)
                scale: 0.6 + 0.4 * view.at(3)
                Blob {
                    anchors.fill: parent
                    size: 112; lobes: 9
                    visible: facePic.status !== Image.Ready
                    fill: view.wrong ? M3.Md.errorContainer : M3.Md.primaryContainer
                    M3.Icon { anchors.centerIn: parent; name: view.leaving ? "lock_open" : "person"; filled: true; size: 52
                        color: view.wrong ? M3.Md.errorContainerInk : M3.Md.primaryContainerInk }
                }
                ClippingRectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: "transparent"
                    visible: facePic.status === Image.Ready
                    border.width: view.wrong ? 3 : 0
                    border.color: M3.Md.error
                    Image { id: facePic; anchors.fill: parent; source: view.picture.length > 0 ? "file://" + view.picture : ""
                        sourceSize.width: 256; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                }
                // A ring breathes around it while the password is checked.
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width + 16; height: width; radius: width / 2
                    color: "transparent"; border.width: 2; border.color: M3.Md.primary
                    visible: view.busy
                    SequentialAnimation on opacity { running: view.busy; loops: Animation.Infinite
                        NumberAnimation { to: 0.2; duration: 500 } NumberAnimation { to: 1; duration: 500 } }
                }
            }
            M3.Txt {
                x: field.lineUp(this)
                y: 122
                role: "titleLarge"; color: "#ffffff"
                opacity: view.at(3)
                text: view.person
            }
        }

        // ---- dots: the lock alone, big, and a dot for every key below it
        Item {
            id: dotsLook
            visible: field.keyed
            width: field.width; height: 160
            Item {
                id: bigLock
                visible: field.look !== "bare"
                width: field.look === "shapes" ? 96 : 120; height: width
                x: field.lineUp(this)
                opacity: view.at(3)
                scale: (0.3 + 0.7 * view.at(3)) * (dotPress.pressed ? 0.94 : 1)
                Behavior on scale { Spring {} }
                rotation: (view.at(3) - 1) * 120
                Blob {
                    id: bigCookie
                    anchors.fill: parent
                    lobes: field.look === "shapes" ? 4 + secret.text.length % 8 : 9
                    fill: view.wrong ? M3.Md.errorContainer : secret.text.length > 0 ? M3.Md.primary : M3.Md.primaryContainer
                    Behavior on fill { Tint {} }
                    RotationAnimation on rotation { running: view.busy && field.keyed; loops: Animation.Infinite; from: bigCookie.rotation; to: bigCookie.rotation + 360; duration: 2400 }
                }
                M3.Icon {
                    anchors.centerIn: parent
                    name: view.leaving ? "lock_open" : "lock"
                    filled: true
                    size: field.look === "shapes" ? 42 : 52
                    color: view.wrong ? M3.Md.errorContainerInk : secret.text.length > 0 ? M3.Md.primaryInk : M3.Md.primaryContainerInk
                    Behavior on color { Tint {} }
                }
                // A click unlocks once something is typed.
                MouseArea { id: dotPress; anchors.fill: parent; enabled: !view.editing && field.here; cursorShape: Qt.PointingHandCursor
                    onClicked: { if (secret.text.length > 0) secret.go(); view.focusField() } }
            }
            // A dot for every key (no more than fit); they breathe while checking.
            Row {
                id: dotRow
                readonly property bool shapes: field.look === "shapes"
                readonly property int most: Math.max(1, Math.floor((field.width + 12) / (shapes ? 36 : 26)))
                x: field.lineUp(this) + field.shakeX
                y: (field.look === "bare" ? 0 : 140) + field.rise - (shapes ? 4 : 0)
                height: shapes ? 28 : 20
                spacing: shapes ? 8 : 12
                opacity: view.at(4)
                Repeater {
                    model: Math.min(secret.text.length, dotRow.most)
                    Item {
                        id: key
                        required property int index
                        width: dotRow.shapes ? 28 : 14; height: width
                        anchors.verticalCenter: parent.verticalCenter
                        scale: 0
                        Component.onCompleted: scale = 1
                        Behavior on scale { Spring {} }
                        property real pulse: 1
                        opacity: view.busy ? pulse : 1
                        SequentialAnimation on pulse {
                            running: view.busy; loops: Animation.Infinite
                            PauseAnimation { duration: key.index * 60 }
                            NumberAnimation { to: 0.3; duration: 360 }
                            NumberAnimation { to: 1; duration: 360 }
                        }
                        Rectangle {
                            visible: !dotRow.shapes
                            anchors.fill: parent; radius: width / 2
                            color: view.wrong ? M3.Md.error : "#ffffff"
                        }
                        // A shape for every key, each a little different.
                        Blob {
                            visible: dotRow.shapes
                            anchors.fill: parent
                            size: 28
                            lobes: [4, 6, 8, 5, 9, 7, 12, 0][key.index % 8]
                            turn: (key.index * 37) % 360
                            fill: view.wrong ? M3.Md.error : [M3.Md.primary, M3.Md.tertiary, M3.Md.secondary, "#ffffff"][key.index % 4]
                        }
                    }
                }
            }
            M3.Txt {
                visible: secret.text.length === 0
                x: field.lineUp(this)
                y: field.look === "bare" ? 0 : 140
                height: 20
                verticalAlignment: Text.AlignVCenter
                role: "bodyLarge"; color: "#ffffff"
                opacity: 0.8 * view.at(4)
                text: view.busy ? Lang.t("Checking…") : Lang.t("Type your password")
            }
        }

        // ---- line: a small lock and the dots over a thin line
        Item {
            id: lineLook
            visible: field.look === "line"
            width: field.width; height: 56
            opacity: view.at(4)
            transform: Translate { x: field.shakeX; y: field.rise }
            M3.Icon {
                id: lineLock
                x: 4; anchors.verticalCenter: parent.verticalCenter
                name: view.leaving ? "lock_open" : view.busy ? "hourglass_top" : "lock"
                filled: true; size: 26
                color: view.wrong ? M3.Md.error : "#ffffff"
            }
            Rectangle {
                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                height: secret.activeFocus || view.wrong ? 2 : 1
                color: view.wrong ? M3.Md.error : secret.activeFocus || view.editing ? M3.Md.primary : Qt.rgba(1, 1, 1, 0.5)
                Behavior on color { Tint {} }
            }
        }

        // The keys go here in every look; in "dots" it is not seen.
        TextInput {
            id: secret
            readonly property bool inPill: field.look === "pill" || field.look === "user"
            x: inPill ? fieldRow.x + (field.look === "pill" ? 88 : 0) + 28 + field.shakeX
                : field.look === "line" ? lineLook.x + 44 + field.shakeX : 0
            y: inPill ? field.fieldY + field.rise : field.look === "line" ? field.rise : field.look === "bare" ? 0 : 140
            width: inPill ? pill.width - 100 : field.look === "line" ? lineLook.width - 52 : field.width
            height: inPill ? 72 : field.look === "line" ? 56 : 20
            opacity: field.keyed ? 0 : view.at(4)
            verticalAlignment: TextInput.AlignVCenter
            focus: !view.editing
            enabled: !view.busy && !view.editing
            echoMode: TextInput.Password
            passwordCharacter: "●"
            color: M3.Md.surfaceInk
            selectionColor: M3.Md.primaryContainer
            font.family: M3.Md.font
            font.pixelSize: 18
            font.letterSpacing: 4
            clip: true
            Component.onCompleted: view.focusField()
            onEnabledChanged: if (enabled) view.focusField()
            onTextEdited: if (view.ctl) view.ctl.wrong = false
            function go() { const t = text; text = ""; if (view.ctl) view.ctl.submit(t) }
            Keys.onReturnPressed: go()
            Keys.onEnterPressed: go()
            // Escape clears the field; in the preview it also closes it.
            Keys.onEscapePressed: { text = ""; if (Shell.previewLock && !Shell.locked) Shell.previewLock = false }
            M3.Txt {
                visible: secret.text.length === 0
                anchors.verticalCenter: parent.verticalCenter
                role: "bodyLarge"
                text: view.busy ? Lang.t("Checking…") : Lang.t("Password")
                color: field.look === "line" ? Qt.rgba(1, 1, 1, 0.7) : M3.Md.surfaceVariantInk
            }
        }

        // What the check said, or that caps lock is on.
        Rectangle {
            id: said
            readonly property string text: view.caps && !view.busy ? Lang.t("Caps lock is on") : view.note
            visible: text.length > 0
            x: field.lineUp(this)
            y: field.below
            width: Math.min(field.width, sn.implicitWidth + 28); height: 36; radius: 18
            color: view.wrong ? M3.Md.errorContainer : M3.Md.alpha(M3.Md.surfaceContainerHigh, 0.8)
            opacity: view.leaving ? 0 : view.at(5)
            Row {
                id: sn
                anchors.centerIn: parent
                spacing: 8
                M3.Icon { anchors.verticalCenter: parent.verticalCenter; name: view.wrong ? "error" : "keyboard_capslock"; size: 18; filled: true
                    color: view.wrong ? M3.Md.errorContainerInk : M3.Md.primary }
                M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; text: said.text
                    color: view.wrong ? M3.Md.errorContainerInk : M3.Md.surfaceInk }
            }
        }
        // What the keys do.
        M3.Txt {
            visible: !said.visible
            x: field.lineUp(this)
            y: field.below + 8
            role: "labelLarge"; color: "#ffffff"
            opacity: view.leaving ? 0 : 0.7 * view.at(6)
            text: Lang.t("Enter unlocks · Esc clears the field")
        }

        // The editor: the field moves like a card, a click picks it.
        Rectangle {
            visible: view.editing && (view.selected === "unlock" || dragField.containsMouse || dragField.drag.active)
            anchors.fill: parent
            anchors.margins: -12
            radius: 48
            color: M3.Md.alpha(M3.Md.primary, view.selected === "unlock" ? 0.1 : 0.05)
            border.width: view.selected === "unlock" ? 3 : 1
            border.color: M3.Md.primary
        }
        MouseArea {
            id: dragField
            anchors.fill: parent
            anchors.margins: -12
            enabled: view.editing
            hoverEnabled: view.editing
            cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            drag.target: field
            drag.threshold: 6
            drag.minimumX: 8; drag.maximumX: view.width - field.width - 8
            drag.minimumY: 16; drag.maximumY: view.height - field.height - 16
            onReleased: {
                if (!drag.active && Math.abs(field.x - field.spot.x) + Math.abs(field.y - field.spot.y) < 2) { view.picked("unlock"); return }
                Widgets.placeLock("unlock", null, Widgets.anchorAt(field.x, field.y, field.width, field.height, view.width, view.height, 16, view.height - 16))
                field.x = Qt.binding(() => field.spot.x)
                field.y = Qt.binding(() => field.spot.y)
            }
        }
    }
}
