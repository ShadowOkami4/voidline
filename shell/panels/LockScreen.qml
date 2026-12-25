import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam
import QtQuick
import QtQuick.Layouts
import qs.applets
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// The lock screen. Uses the compositor's session-lock protocol, so nothing
// underneath is shown or takes input while locked, and the system's own
// password check (PAM, the "login" rules) to unlock. The password is handed
// to PAM and forgotten; the shell never stores or compares it.
//
// PREVIEW (Shell.lockPreview(), `qs -c voidline ipc call shell lockPreview`):
// the very same lock screen in an ordinary overlay window, for screenshots,
// demos and screen recordings. Nothing is locked, and NOTHING typed into it
// goes anywhere: no PAM, no comparison – after a short "Checking…" it plays
// the normal unlock animation and closes. Escape closes it too. The real lock
// above is untouched by this; both show the same `face` component.
Scope {
    id: root

    property string pending: ""
    property string note: ""
    property bool wrong: false
    // Preview only: the pretend check (never PAM).
    property bool previewChecking: false
    readonly property bool busy: pam.active || previewChecking
    // The password was right: the screen takes a moment to wave goodbye.
    property bool leaving: false
    Timer {
        id: leave
        interval: Math.max(1, 280 * Motion.scale)
        onTriggered: {
            if (Shell.previewLock) Shell.previewLock = false
            else Shell.locked = false
            root.leaving = false
        }
    }
    Timer { id: previewCheck; interval: 700; onTriggered: { root.previewChecking = false; root.leaving = true; leave.restart() } }

    function submit(text) {
        if (busy || text.length === 0) return
        wrong = false
        note = ""
        if (Shell.previewLock && !Shell.locked) {
            // Preview: the text is thrown away right here.
            previewChecking = true
            previewCheck.restart()
            return
        }
        pending = text
        if (!pam.start()) { pending = ""; note = Lang.t("The password check could not be started.") ; wrong = true }
    }

    PamContext {
        id: pam
        config: "login"
        onPamMessage: {
            if (responseRequired) { respond(root.pending); root.pending = "" }
            else if (message.length > 0) root.note = message
        }
        onCompleted: result => {
            root.pending = ""
            if (result === PamResult.Success) { root.note = ""; root.leaving = true; leave.restart() }
            else {
                root.wrong = true
                root.note = result === PamResult.MaxTries ? Lang.t("Too many attempts. Wait a moment and try again.") : Lang.t("Wrong password")
            }
        }
        onError: error => { root.pending = ""; root.wrong = true; root.note = Lang.t("The password check failed (") + PamError.toString(error) + ")." }
    }

    // Caps lock is the classic reason for a "wrong" password.
    readonly property bool caps: LockKeys.caps

    // The real lock.
    WlSessionLock {
        id: lock
        locked: Shell.locked

        WlSessionLockSurface {
            id: surface
            color: "#000000"
            Loader { anchors.fill: parent; sourceComponent: face; property var screenRef: surface.screen }
        }
    }

    // The preview: same face, ordinary overlay window, nothing locked.
    LazyLoader {
        active: Shell.previewLock && !Shell.locked

        PanelWindow {
            id: previewWin
            screen: Shell.screen || Quickshell.screens[0]
            anchors { top: true; bottom: true; left: true; right: true }
            exclusiveZone: Shell.coverZone
            color: "#000000"
            WlrLayershell.namespace: "voidline-lock-preview"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            Loader { anchors.fill: parent; sourceComponent: face; property var screenRef: previewWin.screen }
        }
    }

    // Everything you see on the lock screen (used by both the real lock and the preview).
    Component {
        id: face

        Item {
            id: view
            readonly property var screenRef: parent ? parent.screenRef : null
            readonly property int colAlign: Widgets.lockLayout === "left" ? Qt.AlignLeft : (Widgets.lockLayout === "right" ? Qt.AlignRight : Qt.AlignHCenter)
            SystemClock { id: clock; precision: SystemClock.Minutes }

            // Locking: the picture settles, then clock, lock and password
            // field arrive one after the other.
            property real enter: 0
            NumberAnimation on enter { from: 0; to: 1; duration: Math.max(1, 1100 * Motion.scale) }
            function at(step) {
                const t = Math.max(0, Math.min(1, (enter - step * 0.09) / 0.45))
                return 1 - Math.pow(1 - t, 3)
            }
            Connections {
                target: root
                function onWrongChanged() { if (root.wrong) shake.restart() }
            }

            // The wallpaper, playing here: a video or live wallpaper runs in
            // this surface (the desktop's copy rests while locked); a
            // Wallpaper Engine scene is another program's window under the
            // lock, so its renderer hands over frames (about 25 a second)
            // that are shown here, over the scene's picture.
            Item {
                id: wall
                anchors.fill: parent
                opacity: view.at(0)
                scale: 1.12 - 0.12 * view.at(0) + (root.leaving ? 0.06 : 0)
                Behavior on scale { enabled: root.leaving; Spring { duration: Motion.spatialSlow } }
                readonly property string name: view.screenRef ? view.screenRef.name : ""
                readonly property bool frames: EngineRenderer.meant(name) && EngineRenderer.shows(name) && EngineRenderer.framesOn
                property bool ready: false
                onFramesChanged: { EngineGlass.setCopy(name, frames ? 2 : 0, "lock"); if (!frames) ready = false; else settle.restart() }
                Timer { id: settle; interval: 500; onTriggered: wall.ready = wall.frames }
                Component.onCompleted: { EngineGlass.setCopy(name, frames ? 2 : 0, "lock"); if (frames) settle.restart() }
                Component.onDestruction: EngineGlass.setCopy(name, 0, "lock")

                WallpaperView {
                    readonly property var place: Config.fitFor(wall.name)
                    anchors.fill: parent
                    still: Config.wallpaper.length > 0 && view.screenRef ? Config.wallpaperFor(view.screenRef) : ""
                    video: view.screenRef ? Config.videoFor(view.screenRef) : ""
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
                WallpaperScene { id: liveScene; outputName: wall.name; paused: false }
            }
            // A soft shade over the wallpaper, darker towards the bottom.
            Rectangle {
                anchors.fill: parent
                opacity: root.leaving ? 0 : view.at(0)
                Behavior on opacity { enabled: root.leaving; Fade { duration: Motion.effectsSlow } }
                gradient: Gradient {
                    GradientStop { position: 0; color: M3.Md.alpha(M3.Md.scrim, 0.2) }
                    GradientStop { position: 0.55; color: M3.Md.alpha(M3.Md.scrim, 0.35) }
                    GradientStop { position: 1; color: M3.Md.alpha(M3.Md.scrim, 0.7) }
                }
            }

            // Clicking anywhere brings the keyboard back to the password field.
            MouseArea { anchors.fill: parent; onClicked: secret.forceActiveFocus() }

            // ---- top left: the mark, and whether the wallpaper plays ----
            Row {
                x: view.edge; y: 36 - (1 - view.at(1)) * 20
                spacing: 12
                opacity: root.leaving ? 0 : view.at(1)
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
                anchors.right: parent.right; anchors.rightMargin: view.edge
                y: 36 - (1 - view.at(1)) * 20
                spacing: 8
                opacity: root.leaving ? 0 : view.at(1)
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
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { KeyLayout.next(); secret.forceActiveFocus() } }
                }
            }

            // ---- the clock, the lock, the password ----
            Column {
                id: mid
                // Where the column sits: the middle, or to one side.
                readonly property real inset: Math.max(view.edge * 2, view.width * 0.08)
                readonly property real clockScale: ({ large: 1.15, medium: 0.85, small: 0.6 })[Widgets.lockClock] ?? 1.15
                x: Widgets.lockLayout === "left" ? inset : (Widgets.lockLayout === "right" ? view.width - width - inset : (view.width - width) / 2)
                Behavior on x { Spring {} }
                // under the top widgets; without the big clock, in the middle
                y: Math.max(view.edge + (topZone.visible ? topZone.implicitHeight + 36 : 60),
                            Widgets.lockClock === "off" ? (view.height - height) / 2 - 40 : view.height * 0.125)
                width: Math.min(560, parent.width - 32)
                spacing: 36
                opacity: root.leaving ? 0 : 1
                scale: root.leaving ? 1.1 : 1
                Behavior on opacity { Fade {} }
                Behavior on scale { Spring {} }

                Item {
                    visible: Widgets.lockClock !== "off"
                    anchors.horizontalCenter: Widgets.lockLayout === "center" ? parent.horizontalCenter : undefined
                    anchors.right: Widgets.lockLayout === "right" ? parent.right : undefined
                    width: clockFace.implicitWidth * mid.clockScale
                    height: clockFace.implicitHeight * mid.clockScale
                    opacity: view.at(1.5)
                    transform: Translate { y: (view.at(1.5) - 1) * 50 }
                    ClockWidget {
                        id: clockFace
                        transformOrigin: Item.TopLeft
                        scale: mid.clockScale * (0.82 + 0.18 * view.at(1.5))
                        options: ({ style: "stacked", zones: false })
                        backdrop: wall
                    }
                }
                Item { visible: Widgets.lockClock !== "off"; width: 1; height: 10 }

                Row {
                    id: entry
                    anchors.horizontalCenter: Widgets.lockLayout === "center" ? parent.horizontalCenter : undefined
                    anchors.right: Widgets.lockLayout === "right" ? parent.right : undefined
                    spacing: 16
                    // the lock: a cookie; it turns while the password is checked
                    Item {
                        width: 72; height: 72
                        anchors.verticalCenter: parent.verticalCenter
                        opacity: view.at(3)
                        scale: 0.3 + 0.7 * view.at(3)
                        rotation: (view.at(3) - 1) * 120
                        Blob {
                            id: cookie
                            anchors.fill: parent
                            lobes: 9
                            fill: root.wrong ? M3.Md.errorContainer : M3.Md.primaryContainer
                            RotationAnimation on rotation { running: root.busy; loops: Animation.Infinite; from: cookie.rotation; to: cookie.rotation + 360; duration: 2400 }
                        }
                        M3.Icon {
                            anchors.centerIn: parent
                            name: root.leaving ? "lock_open" : "lock"
                            filled: true
                            size: 32
                            color: root.wrong ? M3.Md.errorContainerInk : M3.Md.primaryContainerInk
                        }
                    }
                    Rectangle {
                        width: Math.min(460, mid.width - 88); height: 72; radius: 36
                        color: M3.Md.alpha(M3.Md.surfaceContainerHighest, 0.9)
                        border.width: 2
                        border.color: root.wrong ? M3.Md.error : (secret.activeFocus ? M3.Md.primary : "transparent")
                        Behavior on border.color { Tint {} }
                        opacity: view.at(4)
                        // Rises into place; a wrong password shakes it.
                        transform: Translate { id: nudge; y: (1 - view.at(4)) * 36 }
                        SequentialAnimation {
                            id: shake
                            NumberAnimation { target: nudge; property: "x"; to: -14; duration: 50 }
                            NumberAnimation { target: nudge; property: "x"; to: 12; duration: 70 }
                            NumberAnimation { target: nudge; property: "x"; to: -8; duration: 70 }
                            NumberAnimation { target: nudge; property: "x"; to: 5; duration: 60 }
                            NumberAnimation { target: nudge; property: "x"; to: 0; duration: 60 }
                        }

                        TextInput {
                            id: secret
                            anchors.fill: parent
                            anchors.leftMargin: 28
                            anchors.rightMargin: 72
                            verticalAlignment: TextInput.AlignVCenter
                            focus: true
                            enabled: !root.busy
                            echoMode: TextInput.Password
                            passwordCharacter: "●"
                            color: M3.Md.surfaceInk
                            selectionColor: M3.Md.primaryContainer
                            font.family: M3.Md.font
                            font.pixelSize: 18
                            font.letterSpacing: 4
                            clip: true
                            Component.onCompleted: forceActiveFocus()
                            onEnabledChanged: if (enabled) forceActiveFocus()
                            onTextEdited: root.wrong = false
                            function go() { const t = text; text = ""; root.submit(t) }
                            Keys.onReturnPressed: go()
                            Keys.onEnterPressed: go()
                            // Escape clears the field; in the preview it also closes it.
                            Keys.onEscapePressed: { text = ""; if (Shell.previewLock && !Shell.locked) Shell.previewLock = false }
                            M3.Txt {
                                visible: secret.text.length === 0
                                anchors.verticalCenter: parent.verticalCenter
                                role: "bodyLarge"
                                text: root.busy ? Lang.t("Checking…") : Lang.t("Password")
                                color: M3.Md.surfaceVariantInk
                            }
                        }
                        M3.Interactive {
                            anchors.right: parent.right; anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            width: 56; height: 56
                            restRadius: M3.Md.cornerL; pressedRadius: 12
                            color: secret.text.length > 0 ? M3.Md.primary : M3.Md.surfaceContainerHigh
                            ink: secret.text.length > 0 ? M3.Md.primaryInk : M3.Md.surfaceVariantInk
                            onClicked: { secret.go(); secret.forceActiveFocus() }
                            M3.Icon { anchors.centerIn: parent; name: "arrow_forward"; size: 26
                                color: secret.text.length > 0 ? M3.Md.primaryInk : M3.Md.surfaceVariantInk }
                        }
                    }
                }

                // status: caps lock or what the check said, then counts only
                Row {
                    id: statusAnchor
                    anchors.horizontalCenter: Widgets.lockLayout === "center" ? parent.horizontalCenter : undefined
                    anchors.right: Widgets.lockLayout === "right" ? parent.right : undefined
                    spacing: 8
                    opacity: root.leaving ? 0 : view.at(5)
                    readonly property string said: root.caps && !root.busy ? Lang.t("Caps lock is on") : root.note
                    Rectangle {
                        visible: statusAnchor.said.length > 0
                        width: Math.min(mid.width, sn.implicitWidth + 28); height: 36; radius: 18
                        color: root.wrong ? M3.Md.errorContainer : M3.Md.alpha(M3.Md.surfaceContainerHigh, 0.8)
                        Row {
                            id: sn
                            anchors.centerIn: parent
                            spacing: 8
                            M3.Icon { anchors.verticalCenter: parent.verticalCenter; name: root.wrong ? "error" : "keyboard_capslock"; size: 18; filled: true
                                color: root.wrong ? M3.Md.errorContainerInk : M3.Md.primary }
                            M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; text: statusAnchor.said
                                color: root.wrong ? M3.Md.errorContainerInk : M3.Md.surfaceInk }
                        }
                    }
                    Rectangle {
                        visible: Widgets.lockStatus && Notifs.list.length > 0 && statusAnchor.said.length === 0
                        width: nr.implicitWidth + 28; height: 36; radius: 18
                        color: M3.Md.alpha(M3.Md.surfaceContainerHigh, 0.8)
                        Row {
                            id: nr
                            anchors.centerIn: parent
                            spacing: 8
                            M3.Icon { anchors.verticalCenter: parent.verticalCenter; name: "notifications"; size: 18; filled: true; color: M3.Md.primary }
                            M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"
                                text: (Notifs.list.length === 1 ? Lang.t("1 notification") : Lang.t("%1 notifications", Notifs.list.length)) + " · " + Lang.t("content hidden") }
                        }
                    }
                }
            }

            // bottom middle: what the keys do
            M3.Txt {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom; anchors.bottomMargin: 40
                visible: !view.bottomUsed
                role: "labelLarge"; color: "#ffffff"
                opacity: root.leaving ? 0 : 0.7 * view.at(6)
                text: Lang.t("Enter unlocks · Esc clears the field")
            }
            readonly property bool bottomUsed: Widgets.lockIn("bottom").length > 0 || (!view.sides && (Widgets.lockIn("left").length > 0 || Widgets.lockIn("right").length > 0))

            // ---- widgets: four zones around the password field --------------------------
            // Narrow screens have no room beside it: those cards go to the
            // bottom.
            readonly property bool sides: width >= 1200
            readonly property real edge: 40
            LockWidgets {
                id: topZone
                zone: "top"
                backdrop: wall
                anchors.horizontalCenter: parent.horizontalCenter
                y: view.edge - (1 - view.at(6)) * 24
                maxExtent: view.width - 2 * view.edge
                opacity: root.leaving ? 0 : view.at(6)
            }
            // left and right sit in the bottom corners
            LockWidgets {
                zone: "left"
                vertical: true
                visible: view.sides && ids.length > 0
                backdrop: wall
                x: view.edge + 20 - (1 - view.at(6)) * 30
                anchors.bottom: parent.bottom; anchors.bottomMargin: 60
                maxExtent: view.height * 0.55
                opacity: root.leaving ? 0 : view.at(6)
            }
            LockWidgets {
                zone: "right"
                vertical: true
                visible: view.sides && ids.length > 0
                backdrop: wall
                x: view.width - width - view.edge - 20 + (1 - view.at(6)) * 30
                anchors.bottom: parent.bottom; anchors.bottomMargin: 60
                maxExtent: view.height * 0.55
                opacity: root.leaving ? 0 : view.at(6)
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: view.edge - (1 - view.at(6)) * 30
                spacing: 14
                opacity: root.leaving ? 0 : view.at(6)
                LockWidgets { zone: "left"; visible: !view.sides && ids.length > 0; backdrop: wall; maxExtent: (view.width - 2 * view.edge) / 3 }
                LockWidgets { zone: "bottom"; backdrop: wall; maxExtent: view.width - 2 * view.edge }
                LockWidgets { zone: "right"; visible: !view.sides && ids.length > 0; backdrop: wall; maxExtent: (view.width - 2 * view.edge) / 3 }
            }
        }
    }
}
