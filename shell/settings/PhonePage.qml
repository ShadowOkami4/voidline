import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// Your phone through KDE Connect: install it, open the firewall, pair, and
// then the phone at a glance with what you can do with it.
ColumnLayout {
    id: page
    spacing: 24

    Component.onCompleted: { Phone.watching = true; Phone.refresh() }
    Component.onDestruction: Phone.watching = false

    // Unpairing needs a second click within three seconds.
    property string armed: ""
    Timer { id: disarm; interval: 3000; onTriggered: page.armed = "" }

    readonly property var phone: Phone.main
    readonly property bool blocked: Phone.firewall && !Config.phoneFirewall
    function batteryText(d) {
        if (!d || d.charge < 0) return ""
        return Lang.t("%1 % battery", d.charge) + (d.charging ? " · " + Lang.t("charging") : "")
    }

    // ---- at a glance ---------------------------------------------------------------------
    HeroCard {
        icon: page.phone ? (page.phone.type === "tablet" ? "tablet_android" : "smartphone") : "phonelink"
        lobes: 5
        active: !!page.phone && page.phone.reachable
        busy: Phone.installed && !page.phone && Phone.nearby.length === 0
        title: !Phone.read ? Lang.t("Phone")
            : !Phone.installed ? Lang.t("Connect your phone")
            : page.phone ? page.phone.name
            : Lang.t("No phone paired yet")
        subtitle: !Phone.read ? ""
            : !Phone.installed ? Lang.t("See its notifications here, ring it when it is lost, share the clipboard and files. Uses KDE Connect, free for Android and iPhone.")
            : page.phone ? (page.phone.reachable ? Lang.t("Connected") + (page.batteryText(page.phone) ? " · " + page.batteryText(page.phone) : "")
                : Lang.t("Paired, but not in reach. Is it on the same Wi-Fi?"))
            : Lang.t("Install KDE Connect on the phone, open it on the same Wi-Fi, and this computer (%1) shows up there.", Phone.myName || "…")

        Btn {
            visible: Phone.read && !Phone.installed
            filled: true
            text: Packages.busy === "KDE Connect" ? Lang.t("Installing…") : Lang.t("Install")
            enabledInput: Packages.busy === ""
            onClicked: Packages.install({ source: "pacman", id: "kdeconnect", name: "KDE Connect" })
        }

        extra: GridLayout {
            Layout.fillWidth: true
            visible: !!page.phone && page.phone.reachable
            columns: 4
            columnSpacing: 8
            rowSpacing: 8
            Repeater {
                model: [
                    { icon: "ring_volume", label: Lang.t("Ring it"), act: "ring" },
                    { icon: "content_paste_go", label: Lang.t("Send clipboard"), act: "clip" },
                    { icon: "notifications_active", label: Lang.t("Ping"), act: "ping" },
                    { icon: "open_in_new", label: Lang.t("Files and more"), act: "app" }
                ]
                Tile {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    icon: modelData.icon
                    title: modelData.label
                    onClicked: {
                        const id = page.phone.id
                        if (modelData.act === "ring") Phone.ring(id)
                        else if (modelData.act === "clip") Phone.sendClipboard(id)
                        else if (modelData.act === "ping") Phone.ping(id)
                        else Phone.openApp()
                    }
                }
            }
        }
    }

    // ---- firewall ------------------------------------------------------------------------
    Rectangle {
        Layout.fillWidth: true
        visible: Phone.installed && page.blocked
        implicitHeight: fwRow.implicitHeight + 32
        radius: Theme.cornerXL
        color: Theme.errorContainer
        RowLayout {
            id: fwRow
            x: 20
            width: parent.width - 40
            anchors.verticalCenter: parent.verticalCenter
            spacing: 14
            MIcon { icon: "shield"; size: 26; color: Theme.inkOnErrorContainer }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Label { Layout.fillWidth: true; text: Lang.t("The firewall blocks the phone"); font.weight: Font.Bold; color: Theme.inkOnErrorContainer }
                Label {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: Lang.t("ufw is on. KDE Connect needs the ports 1714 to 1764 open in the local network. Asks for your password.")
                    font.pixelSize: Theme.textLabel + 1
                    color: Theme.inkOnErrorContainer
                }
            }
            Btn { filled: true; text: Lang.t("Allow"); enabledInput: Packages.busy === ""; onClicked: Phone.openFirewall() }
        }
    }

    // ---- the phone asks to pair ------------------------------------------------------------
    SegGroup {
        visible: Phone.asking.length > 0
        title: Lang.t("Wants to pair")
        Repeater {
            model: Phone.asking
            SegItem {
                required property var modelData
                icon: "add_link"
                hue: 2
                lobes: 8
                title: modelData.name
                description: Lang.t("Check that the same code shows on the phone, then accept.")
                Row {
                    spacing: 8
                    Btn { text: Lang.t("Reject"); onClicked: Phone.reject(modelData.id) }
                    Btn { filled: true; text: Lang.t("Accept"); onClicked: Phone.accept(modelData.id) }
                }
            }
        }
    }

    // ---- paired ---------------------------------------------------------------------------
    SegGroup {
        visible: Phone.paired.length > 0
        title: Lang.t("Paired")
        Repeater {
            model: Phone.paired
            SegItem {
                id: pairedRow
                required property var modelData
                required property int index
                readonly property bool hot: page.armed === modelData.id
                icon: modelData.type === "tablet" ? "tablet_android" : (modelData.type === "desktop" || modelData.type === "laptop" ? "computer" : "smartphone")
                hue: index + 1
                lobes: [5, 8, 0, 4][index % 4]
                title: modelData.name
                description: (modelData.reachable ? Lang.t("Connected") : Lang.t("Not in reach")) + (page.batteryText(modelData) ? "  ·  " + page.batteryText(modelData) : "")
                Btn {
                    danger: pairedRow.hot
                    text: pairedRow.hot ? Lang.t("Really unpair?") : Lang.t("Unpair")
                    onClicked: {
                        if (!pairedRow.hot) { page.armed = pairedRow.modelData.id; disarm.restart(); return }
                        page.armed = ""
                        Phone.unpair(pairedRow.modelData.id)
                    }
                }
            }
        }
    }

    // ---- found nearby ----------------------------------------------------------------------
    SegGroup {
        visible: Phone.installed
        title: Lang.t("Nearby")
        Repeater {
            model: Phone.nearby
            SegItem {
                required property var modelData
                required property int index
                icon: modelData.type === "tablet" ? "tablet_android" : (modelData.type === "desktop" || modelData.type === "laptop" ? "computer" : "smartphone")
                hue: index + 3
                lobes: [8, 0, 4, 5][index % 4]
                title: modelData.name
                description: modelData.pair === 1 ? Lang.t("Asked. Accept on the phone.") : Lang.t("Not paired")
                Btn {
                    filled: modelData.pair !== 1
                    text: modelData.pair === 1 ? Lang.t("Waiting…") : Lang.t("Pair")
                    enabledInput: modelData.pair !== 1
                    onClicked: Phone.pair(modelData.id)
                }
            }
        }
        SegItem {
            icon: "wifi_find"
            hue: 0
            lobes: 4
            title: Phone.nearby.length > 0 ? Lang.t("Not there?") : Lang.t("Looking for phones…")
            description: Lang.t("Open KDE Connect on the phone, on the same Wi-Fi as this computer. It finds this one as “%1”.", Phone.myName || "…")
        }
    }

    // ---- apps allowed to control this computer ---------------------------------------------
    SegGroup {
        visible: Config.remoteAllowed.length > 0
        title: Lang.t("Always allowed to control this computer")
        Repeater {
            model: Config.remoteAllowed
            SegItem {
                required property string modelData
                required property int index
                appIcon: RemoteAccess.iconOf(modelData)
                icon: appIcon.length > 0 ? "" : "settings_remote"
                hue: index + 2
                lobes: [4, 8, 0, 5][index % 4]
                title: RemoteAccess.nameOf(modelData)
                description: modelData + "  ·  " + Lang.t("Asks again after you take it off.")
                Btn { text: Lang.t("Take off"); onClicked: RemoteAccess.forget(modelData) }
            }
        }
    }

    // A text button: tonal, filled or danger.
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
