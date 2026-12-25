import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.m3 as M3

// An API key you give Voidline (keys.py): typed here, handed to keys.py on
// its input and kept in the keyring (gnome-keyring, KWallet). The shell only
// learns whether one is saved; it never reads it back.
M3.ListItem {
    id: kf
    property string name: ""          // keys.py name: steam-web-api | steamgriddb
    property string link: ""          // where to get one
    property bool saved: false
    property bool busy: false
    signal changed()
    width: parent?.width ?? 0
    icon: "key"; accent: 3; lobes: 9
    supporting: saved ? Lang.t("Saved in your keyring") : Lang.t("Get one at %1", link)

    function check() { has.running = true }
    Component.onCompleted: check()
    Process {
        id: has
        command: ["python3", Quickshell.shellDir + "/keys.py", "has", kf.name]
        stdout: StdioCollector { onStreamFinished: kf.saved = text.trim() === "yes" }
    }
    Process {
        id: store
        property string value: ""
        command: ["python3", Quickshell.shellDir + "/keys.py", "set", kf.name]
        stdinEnabled: true
        onStarted: { write(value); value = ""; stdinEnabled = false }
        onExited: { kf.busy = false; stdinEnabled = true; kf.check(); kf.changed() }
    }
    Process {
        id: forget
        command: ["python3", Quickshell.shellDir + "/keys.py", "forget", kf.name]
        onExited: { kf.busy = false; kf.check(); kf.changed() }
    }
    function save(text) {
        if (!text.trim() || busy) return
        busy = true
        store.value = text.trim()
        store.running = true
    }

    trailing: Component {
        Row {
            spacing: 8
            Rectangle {
                visible: !kf.saved
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(110, Math.min(240, kf.width - 420)); height: 40; radius: 20
                color: M3.Md.surfaceContainerHighest
                border.width: field.activeFocus ? 2 : 0; border.color: M3.Md.primary
                TextInput {
                    id: field
                    anchors { left: parent.left; right: parent.right; margins: 16; verticalCenter: parent.verticalCenter }
                    echoMode: TextInput.Password
                    color: M3.Md.surfaceInk; font.family: M3.Md.font; font.pixelSize: 14; clip: true
                    Keys.onReturnPressed: { kf.save(text); text = "" }
                    Accessible.name: kf.headline
                    M3.Txt { visible: !field.text; anchors.verticalCenter: parent.verticalCenter; role: "bodyMedium"; color: M3.Md.surfaceVariantInk; text: Lang.t("Paste the key") }
                }
            }
            M3.Button {
                anchors.verticalCenter: parent.verticalCenter
                variant: kf.saved ? "text" : "filled"
                text: kf.saved ? Lang.t("Remove") : Lang.t("Save")
                enabled: !kf.busy && (kf.saved || field.text.trim() !== "")
                onClicked: {
                    if (kf.saved) { kf.busy = true; forget.running = true }
                    else { kf.save(field.text); field.text = "" }
                }
            }
        }
    }
}
