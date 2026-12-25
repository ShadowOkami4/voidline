import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Polkit
import QtQuick
import Quickshell.Io
import Quickshell.Widgets
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// The password dialog (polkit agent). When an app or a setting needs
// administrator rights, the system asks here. The password goes straight to
// the system's own check and is never stored. If another agent is already
// running in the session, this one stays out of the way.
Scope {
    id: root

    PolkitAgent { id: agent }
    // A competing agent may already own the session. Never displace it.
    Timer {
        interval: 3000
        running: true
        onTriggered: if (!agent.isRegistered)
            console.warn("Voidline Polkit agent is not registered. Check the session bus and existing authentication agents.")
    }
    readonly property var flow: agent.flow
    readonly property string originalMessage: flow?.message ?? ""
    readonly property bool snapshotAndUpdate: flow?.actionId === "org.freedesktop.policykit.exec"
        && Packages.busyKind === "update" && Packages.stage === "snapshot"
        && originalMessage.includes("/usr/bin/sh -c sh -c")
        && originalMessage.includes(Backup.updateNote)
    readonly property string requestSummary: snapshotAndUpdate
        ? Lang.t("Create a system snapshot and install system updates")
        : originalMessage


    // Who is asked: the name and picture of the account (the same facts
    // the Account page shows; nothing else is read).
    property string userName: Quickshell.env("USER") || ""
    property string face: ""
    Process {
        running: true
        command: ["sh", "-c", "getent passwd \"$USER\" | cut -d: -f5 | cut -d, -f1; [ -f \"$HOME/.face\" ] && echo \"$HOME/.face\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.split("\n")
                if ((l[0] || "").trim()) root.userName = l[0].trim()
                if ((l[1] || "").trim()) root.face = l[1].trim()
            }
        }
    }

    LazyLoader {
        active: agent.isActive && !!root.flow

        PanelWindow {
            id: win
            anchors { top: true; bottom: true; left: true; right: true }
            exclusiveZone: Shell.coverZone
            color: M3.Md.alpha(M3.Md.scrim, 0.5)
            WlrLayershell.namespace: "voidline-auth"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            function cancel() { if (root.flow) root.flow.cancelAuthenticationRequest() }
            function send() {
                if (!root.flow || !root.flow.isResponseRequired) return
                root.flow.submit(secret.text)
                secret.text = ""
            }
            property bool details: false
            property bool reveal: false
            readonly property bool failed: !!root.flow && root.flow.failed

            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

            SysDialog {
                anchors.centerIn: parent
                width: Math.min(540, parent.width - 32)
                icon: "admin_panel_settings"; lobes: 9
                title: Lang.t("Administrator rights needed")
                text: root.requestSummary

                // what exactly is asked for
                M3.Txt {
                    width: parent.width
                    visible: win.details && root.snapshotAndUpdate
                    text: visible ? root.originalMessage : ""
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    role: "bodySmall"; color: M3.Md.surfaceVariantInk
                }
                M3.Txt {
                    width: parent.width
                    visible: win.details && text.length > 0
                    text: root.flow?.actionId ?? ""
                    textFormat: Text.PlainText
                    wrapMode: Text.WrapAnywhere
                    role: "bodySmall"; color: M3.Md.surfaceVariantInk
                }

                // the account that confirms
                Rectangle {
                    width: parent.width; height: 64; radius: 32
                    color: M3.Md.surfaceContainerHighest
                    Row {
                        x: 8; anchors.verticalCenter: parent.verticalCenter; spacing: 12
                        Rectangle {
                            width: 48; height: 48; radius: 24; color: M3.Md.tertiaryContainer
                            M3.Txt { anchors.centerIn: parent; visible: !photo.visible; role: "titleMedium"; color: M3.Md.tertiaryContainerInk
                                text: root.userName.length ? root.userName.charAt(0).toUpperCase() : "?" }
                            ClippingRectangle {
                                id: photo
                                anchors.fill: parent; radius: 24
                                color: "transparent"
                                visible: root.face.length > 0 && img.status === Image.Ready
                                Image { id: img; anchors.fill: parent; source: root.face.length ? "file://" + root.face : ""; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(96, 96); cache: false }
                            }
                        }
                        M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleMedium"; text: root.userName }
                    }
                }

                // the password (outlined field, the label sits in the border)
                Rectangle {
                    width: parent.width; height: 60; radius: 16
                    color: "transparent"
                    border.width: 2
                    border.color: win.failed ? M3.Md.error : M3.Md.primary
                    Rectangle {
                        x: 14; y: -10; width: pl.implicitWidth + 10; height: 20; color: M3.Md.surfaceContainerHigh
                        M3.Txt { id: pl; anchors.centerIn: parent; role: "labelMedium"; color: win.failed ? M3.Md.error : M3.Md.primary
                            text: root.flow && root.flow.inputPrompt ? root.flow.inputPrompt.replace(/:\s*$/, "") : Lang.t("Password") }
                    }
                    TextInput {
                        id: secret
                        anchors.fill: parent
                        anchors.leftMargin: 20
                        anchors.rightMargin: 56
                        verticalAlignment: TextInput.AlignVCenter
                        focus: true
                        echoMode: (root.flow && root.flow.responseVisible) || win.reveal ? TextInput.Normal : TextInput.Password
                        color: M3.Md.surfaceInk
                        selectionColor: M3.Md.primaryContainer
                        font.family: M3.Md.font
                        font.features: ({ "liga": 0, "clig": 0 })
                        font.pixelSize: 18
                        clip: true
                        Component.onCompleted: forceActiveFocus()
                        Keys.onReturnPressed: win.send()
                        Keys.onEnterPressed: win.send()
                        Keys.onEscapePressed: win.cancel()
                    }
                    M3.IconButton {
                        anchors.right: parent.right; anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !(root.flow && root.flow.responseVisible)
                        icon: win.reveal ? "visibility_off" : "visibility"
                        tip: win.reveal ? Lang.t("Hide") : Lang.t("Show")
                        onClicked: { win.reveal = !win.reveal; secret.forceActiveFocus() }
                    }
                }

                // a wrong password, or what the system adds
                Row {
                    spacing: 8
                    width: parent.width
                    readonly property string said: !root.flow ? "" : (root.flow.supplementaryMessage || (root.flow.failed ? Lang.t("That did not work. Try again.") : ""))
                    readonly property bool bad: !!root.flow && (root.flow.failed || root.flow.supplementaryIsError)
                    M3.Icon { anchors.verticalCenter: parent.verticalCenter; name: parent.said ? (parent.bad ? "error" : "info") : "info"; size: 18
                        color: parent.bad && parent.said ? M3.Md.error : M3.Md.surfaceVariantInk }
                    M3.Txt {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 26
                        wrapMode: Text.Wrap
                        role: "bodySmall"
                        color: parent.bad && parent.said ? M3.Md.error : M3.Md.surfaceVariantInk
                        text: parent.said || Lang.t("Goes straight to the system's check, never stored.")
                    }
                }

                Item {
                    width: parent.width; height: 56
                    M3.Button {
                        anchors.left: parent.left; anchors.leftMargin: -12
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !!root.flow?.actionId
                        variant: "text"
                        text: win.details ? Lang.t("Less") : Lang.t("Details")
                        onClicked: win.details = !win.details
                    }
                    Row {
                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        spacing: 8
                        M3.Button { variant: "text"; size: "medium"; text: Lang.t("Cancel"); onClicked: win.cancel() }
                        M3.Button { variant: "filled"; size: "medium"; text: Lang.t("Confirm"); onClicked: win.send() }
                    }
                }
            }
        }
    }
}
