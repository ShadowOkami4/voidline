import QtQuick
import qs.widgets

// Netzwerk. The connection in use as the hero (this PC is wired), Wi-Fi as
// a list sorted by signal, and the rarer things (VPN, hotspot, proxy) in
// one group. Names are simulated except the wired device; no password is
// read or shown.
Scroller {
    id: page
    maxWidth: 1200
    readonly property bool wide: bodyWidth >= 860
    property bool wifi: true
    property bool airplane: false
    property string joining: ""
    readonly property var nets: [
        { ssid: "Okami", signal: 100, lock: true, known: true },
        { ssid: "Okami (2.4)", signal: 100, lock: true, known: true },
        { ssid: "Nachbar-WLAN", signal: 69, lock: true, known: false },
        { ssid: "FRITZ!Box 7590", signal: 65, lock: true, known: false },
        { ssid: "Gast", signal: 44, lock: false, known: false }
    ]
    function bars(s) { return s >= 75 ? "signal_wifi_4_bar" : s >= 50 ? "network_wifi_3_bar" : s >= 30 ? "network_wifi_2_bar" : "network_wifi_1_bar" }

    Column {
        width: parent.width
        spacing: 32

        Hero {
            width: parent.width
            icon: "lan"
            label: "Verbunden über Kabel · enp7s0"
            big: page.airplane ? "Flugmodus" : "Online"
            text: page.airplane ? "Alle Funkverbindungen sind aus. Das Kabel bleibt verbunden." : "1 Gbit/s · IPv4 und IPv6 · Tempo-Werte simuliert"
            sideWidth: 0.45
            slotHeight: 128
            // Three facts as tonal tiles.
            Grid {
                anchors.fill: parent
                columns: 2; spacing: 8
                Repeater {
                    model: [
                        { l: "Herunterladen", v: "86 Mbit/s", i: "south" },
                        { l: "Hochladen", v: "12 Mbit/s", i: "north" },
                        { l: "Ping", v: "14 ms", i: "speed" },
                        { l: "Heute", v: "3,2 GB", i: "data_usage" }
                    ]
                    Rectangle {
                        required property var modelData
                        width: (parent.width - 8) / 2; height: 60
                        radius: Md.cornerL
                        color: Md.alpha(Md.primaryContainerInk, 0.12)
                        Icon { x: 12; anchors.verticalCenter: parent.verticalCenter; name: modelData.i; size: 20; color: Md.primaryContainerInk }
                        Column {
                            x: 42; anchors.verticalCenter: parent.verticalCenter
                            Txt { role: "labelSmall"; text: modelData.l; color: Md.primaryContainerInk; opacity: 0.8 }
                            Txt { role: "titleMedium"; emphasized: true; text: modelData.v; color: Md.primaryContainerInk }
                        }
                    }
                }
            }
        }

        Grid {
            id: g
            width: parent.width
            columns: page.wide ? 2 : 1
            columnSpacing: 24; rowSpacing: 32
            readonly property real colW: page.wide ? (width - columnSpacing) / 2 : width

            Column {
                width: g.colW
                spacing: 8
                Section {
                    title: "WLAN"
                    Switch { checked: page.wifi && !page.airplane; onToggled: page.wifi = !page.wifi }
                }
                Rectangle {
                    visible: !page.wifi || page.airplane
                    width: parent.width; height: 96
                    radius: Md.cornerL
                    color: Md.surfaceContainer
                    Txt { anchors.centerIn: parent; width: parent.width - 48; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; role: "bodyMedium"; color: Md.surfaceVariantInk
                        text: "WLAN ist aus. Dieser PC ist über das Kabel online." }
                }
                Column {
                    visible: page.wifi && !page.airplane
                    width: parent.width
                    spacing: 2
                    Repeater {
                        model: page.nets
                        ListItem {
                            id: n
                            required property var modelData
                            required property int index
                            first: index === 0; last: index === page.nets.length - 1
                            icon: page.bars(modelData.signal)
                            accent: modelData.known ? 0 : 5
                            lobes: modelData.known ? 8 : 0
                            headline: modelData.ssid
                            supporting: page.joining === modelData.ssid ? "Verbinde…" : modelData.known ? "Gespeichert · verbindet sich, wenn das Kabel fehlt" : modelData.lock ? "Gesichert" : "Offen – andere können mitlesen"
                            trailing: Component { Icon { name: n.modelData.lock ? "lock" : "lock_open"; size: 18; color: Md.surfaceVariantInk } }
                            onClicked: { page.joining = modelData.ssid; page.Window.window.snack("Im Prototyp wird nicht verbunden") }
                        }
                    }
                }
                Button { variant: "text"; icon: "add"; text: "Verborgenes Netzwerk"; onClicked: page.Window.window.snack("Würde nach Name und Passwort fragen") }
            }

            Column {
                width: g.colW
                spacing: 8
                Section { title: "Mehr" }
                ListGroup {
                    width: parent.width
                    ListItem { icon: "flight"; accent: 3; lobes: 5; headline: "Flugmodus"; supporting: "WLAN und Bluetooth aus"; toggle: true; checked: page.airplane; onClicked: page.airplane = !page.airplane }
                    ListItem { icon: "vpn_lock"; accent: 1; lobes: 9; headline: "VPN"; supporting: "Keins eingerichtet"; chevron: true }
                    ListItem { icon: "wifi_tethering"; accent: 2; lobes: 4; headline: "Hotspot"; supporting: "Teilt das Kabel-Internet per WLAN"; toggle: true; checked: false }
                    ListItem { icon: "dns"; accent: 4; lobes: 8; headline: "DNS"; value: "Automatisch"; chevron: true }
                    ListItem { icon: "public"; accent: 0; lobes: 0; headline: "Proxy"; value: "Aus"; chevron: true }
                }
                Section { title: "Dieses Gerät" }
                ListGroup {
                    width: parent.width
                    ListItem { icon: "badge"; accent: 5; lobes: 5; headline: "Name im Netzwerk"; value: "voidline-pc"; chevron: true }
                    ListItem { icon: "visibility_off"; accent: 2; lobes: 8; headline: "Zufällige Hardware-Adresse"; supporting: "In fremden WLANs schwerer wiederzuerkennen"; toggle: true; checked: true }
                }
            }
        }
    }
}
