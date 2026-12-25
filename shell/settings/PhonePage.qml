import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Your phone through KDE Connect: install it, open the firewall, pair, and
// then the phone at a glance with what you can do with it, as the page's
// hero; asking, paired and nearby phones as M3 lists.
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

    function glyph(d) { return d.type === "tablet" ? "tablet_android" : (d.type === "desktop" || d.type === "laptop" ? "computer" : "smartphone") }

    // ---- at a glance ---------------------------------------------------------------------
    M3.Hero {
        Layout.fillWidth: true
        variant: !!page.phone && page.phone.reachable ? "primary" : "filled"
        icon: page.phone ? page.glyph(page.phone) : "phonelink"
        label: Lang.t("Phone") + (Phone.installed ? " · KDE Connect" : "")
        big: !Phone.read ? "" : !Phone.installed ? Lang.t("Connect your phone")
            : page.phone ? page.phone.name : Lang.t("No phone paired yet")
        text: !Phone.read ? ""
            : !Phone.installed ? Lang.t("See its notifications here, ring it when it is lost, share the clipboard and files. Uses KDE Connect, free for Android and iPhone.")
            : page.phone ? (page.phone.reachable ? Lang.t("Connected") + (page.batteryText(page.phone) ? " · " + page.batteryText(page.phone) : "")
                : Lang.t("Paired, but not in reach. Is it on the same Wi-Fi?"))
            : Lang.t("Install KDE Connect on the phone, open it on the same Wi-Fi, and this computer (%1) shows up there.", Phone.myName || "…")
        sideWidth: 0.45
        slotHeight: Phone.read && !Phone.installed ? 56 : (!!page.phone && page.phone.reachable ? 104 : 0)
        M3.Button {
            visible: Phone.read && !Phone.installed
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            size: "medium"
            icon: "download"
            text: Packages.busy === "KDE Connect" ? Lang.t("Installing…") : Lang.t("Install")
            interactive: Packages.busy === ""
            onClicked: Packages.install({ source: "pacman", id: "kdeconnect", name: "KDE Connect" })
        }
        Grid {
            visible: !!page.phone && page.phone.reachable
            anchors.fill: parent
            columns: 2
            spacing: 8
            Repeater {
                model: [
                    { icon: "ring_volume", label: Lang.t("Ring it"), act: "ring" },
                    { icon: "content_paste_go", label: Lang.t("Send clipboard"), act: "clip" },
                    { icon: "notifications_active", label: Lang.t("Ping"), act: "ping" },
                    { icon: "open_in_new", label: Lang.t("Files and more"), act: "app" }
                ]
                M3.Button {
                    required property var modelData
                    width: (parent.width - 8) / 2
                    height: 48
                    variant: "tonal"
                    icon: modelData.icon
                    text: modelData.label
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
        radius: M3.Md.cornerXL
        color: M3.Md.errorContainer
        RowLayout {
            id: fwRow
            x: 20
            width: parent.width - 40
            anchors.verticalCenter: parent.verticalCenter
            spacing: 14
            M3.Icon { name: "shield"; size: 26; filled: true; color: M3.Md.errorContainerInk }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                M3.Txt { Layout.fillWidth: true; role: "titleSmall"; text: Lang.t("The firewall blocks the phone"); color: M3.Md.errorContainerInk }
                M3.Txt {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    role: "bodySmall"
                    text: Lang.t("ufw is on. KDE Connect needs the ports 1714 to 1764 open in the local network. Asks for your password.")
                    color: M3.Md.errorContainerInk
                }
            }
            M3.Button { text: Lang.t("Allow"); interactive: Packages.busy === ""; onClicked: Phone.openFirewall() }
        }
    }

    // ---- the phone asks to pair ------------------------------------------------------------
    M3.ListGroup {
        visible: Phone.asking.length > 0
        Layout.fillWidth: true
        title: Lang.t("Wants to pair")
        Repeater {
            model: Phone.asking
            M3.ListItem {
                id: ask
                required property var modelData
                width: parent?.width ?? 0
                icon: "add_link"; accent: 2; lobes: 8
                headline: modelData.name
                supporting: Lang.t("Check that the same code shows on the phone, then accept.")
                trailing: Component {
                    Row {
                        spacing: 8
                        M3.Button { variant: "text"; text: Lang.t("Reject"); onClicked: Phone.reject(ask.modelData.id) }
                        M3.Button { text: Lang.t("Accept"); onClicked: Phone.accept(ask.modelData.id) }
                    }
                }
            }
        }
    }

    // ---- paired ---------------------------------------------------------------------------
    M3.ListGroup {
        visible: Phone.paired.length > 0
        Layout.fillWidth: true
        title: Lang.t("Paired")
        Repeater {
            model: Phone.paired
            M3.ListItem {
                id: pairedRow
                required property var modelData
                required property int index
                readonly property bool hot: page.armed === modelData.id
                width: parent?.width ?? 0
                icon: page.glyph(modelData); accent: index + 1; lobes: [5, 8, 0, 4][index % 4]
                headline: modelData.name
                supporting: (modelData.reachable ? Lang.t("Connected") : Lang.t("Not in reach")) + (page.batteryText(modelData) ? "  ·  " + page.batteryText(modelData) : "")
                trailing: Component {
                    M3.Button {
                        variant: pairedRow.hot ? "filled" : "tonal"
                        color: pairedRow.hot ? M3.Md.errorContainer : M3.Md.secondaryContainer
                        content: pairedRow.hot ? M3.Md.errorContainerInk : M3.Md.secondaryContainerInk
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
    }

    // ---- found nearby ----------------------------------------------------------------------
    M3.ListGroup {
        visible: Phone.installed
        Layout.fillWidth: true
        title: Lang.t("Nearby")
        Repeater {
            model: Phone.nearby
            M3.ListItem {
                id: nearRow
                required property var modelData
                required property int index
                width: parent?.width ?? 0
                icon: page.glyph(modelData); accent: index + 3; lobes: [8, 0, 4, 5][index % 4]
                headline: modelData.name
                supporting: modelData.pair === 1 ? Lang.t("Asked. Accept on the phone.") : Lang.t("Not paired")
                trailing: Component {
                    M3.Button {
                        variant: nearRow.modelData.pair === 1 ? "tonal" : "filled"
                        text: nearRow.modelData.pair === 1 ? Lang.t("Waiting…") : Lang.t("Pair")
                        interactive: nearRow.modelData.pair !== 1
                        onClicked: Phone.pair(nearRow.modelData.id)
                    }
                }
            }
        }
        M3.ListItem {
            width: parent?.width ?? 0
            icon: "wifi_find"; accent: 0; lobes: 4
            headline: Phone.nearby.length > 0 ? Lang.t("Not there?") : Lang.t("Looking for phones…")
            supporting: Lang.t("Open KDE Connect on the phone, on the same Wi-Fi as this computer. It finds this one as “%1”.", Phone.myName || "…")
        }
    }

    // ---- apps allowed to control this computer ---------------------------------------------
    M3.ListGroup {
        visible: Config.remoteAllowed.length > 0
        Layout.fillWidth: true
        title: Lang.t("Always allowed to control this computer")
        Repeater {
            model: Config.remoteAllowed
            M3.ListItem {
                id: remoteRow
                required property string modelData
                required property int index
                readonly property string appIcon: RemoteAccess.iconOf(modelData)
                width: parent?.width ?? 0
                icon: appIcon.length > 0 ? "" : "settings_remote"
                textInset: appIcon.length > 0 ? 40 : 0
                accent: index + 2; lobes: [4, 8, 0, 5][index % 4]
                headline: RemoteAccess.nameOf(modelData)
                supporting: modelData + "  ·  " + Lang.t("Asks again after you take it off.")
                AppIcon { visible: remoteRow.appIcon.length > 0; x: 20; anchors.verticalCenter: parent.verticalCenter; size: 32; icon: remoteRow.appIcon; name: RemoteAccess.nameOf(remoteRow.modelData) }
                trailing: Component { M3.Button { variant: "tonal"; text: Lang.t("Take off"); onClicked: RemoteAccess.forget(remoteRow.modelData) } }
            }
        }
    }
}
