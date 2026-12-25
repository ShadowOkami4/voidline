import Quickshell
import Quickshell.Io
import QtQuick
import qs.widgets

// The system's questions, redone in one build (AuthDialog, OpenWithDialog,
// PairDialog): a shaped symbol, the question as a headline, only what is
// needed to answer it, two buttons at the bottom right. Shown side by side
// here; one at a time in use. The password field is a picture: nothing can
// be typed. "Öffnen mit" lists the apps this computer has for PDF files.
Item {
    id: dm
    width: 1920; height: 1200

    DeskBg { dim: 0.5 }

    // Real apps for PDF files, read-only (gio mime).
    property var pdfApps: []
    Process {
        running: true
        command: ["sh", "-c", "LC_ALL=C gio mime application/pdf 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                const ids = []
                for (const l of text.split("\n")) { const m = l.trim().match(/^([^\s:]+)\.desktop$/); if (m && !ids.includes(m[1])) ids.push(m[1]) }
                dm.pdfApps = ids.map(id => DesktopEntries.applications.values.find(e => e.id === id)).filter(e => !!e).slice(0, 4)
            }
        }
    }

    component Dlg: Rectangle {
        width: 540
        radius: 40
        color: Md.surfaceContainerHigh
        default property alias body: col.data
        property string icon: ""
        property int lobes: 9
        property color fill: Md.primaryContainer
        property color ink: Md.primaryContainerInk
        property string title: ""
        property string text: ""
        height: col.height + 64
        Column {
            id: col
            x: 32; y: 32; width: parent.width - 64
            spacing: 18
            Blob { size: 64; lobes: parent.parent.lobes; fill: parent.parent.fill
                Icon { anchors.centerIn: parent; name: parent.parent.parent.icon; size: 32; filled: true; color: parent.parent.parent.ink } }
            Txt { width: parent.width; wrapMode: Text.WordWrap; role: "headlineSmall"; text: parent.parent.title }
            Txt { visible: text !== ""; width: parent.width; wrapMode: Text.WordWrap; role: "bodyLarge"; color: Md.surfaceVariantInk; text: parent.parent.text }
        }
    }

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 170
        spacing: 40

        // ---- password (polkit) ----
        Dlg {
            icon: "admin_panel_settings"; lobes: 9
            title: Proto.t("Administratorrechte nötig")
            text: Proto.t("„Einstellungen“ möchte die Systemzeit ändern.")
            Rectangle {
                width: parent.width; height: 64; radius: 32
                color: Md.surfaceContainerHighest
                Row { x: 8; anchors.verticalCenter: parent.verticalCenter; spacing: 12
                    Rectangle { width: 48; height: 48; radius: 24; color: Md.tertiaryContainer
                        Txt { anchors.centerIn: parent; role: "titleMedium"; text: "B"; color: Md.tertiaryContainerInk } }
                    Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleMedium"; text: Proto.t("Benutzer") } }
            }
            Rectangle {
                width: parent.width; height: 60; radius: 16
                color: "transparent"
                border.width: 2; border.color: Md.primary
                Rectangle { x: 14; y: -10; width: pl.implicitWidth + 10; height: 20; color: Md.surfaceContainerHigh
                    Txt { id: pl; anchors.centerIn: parent; role: "labelMedium"; color: Md.primary; text: Proto.t("Passwort") } }
                Rectangle { x: 20; anchors.verticalCenter: parent.verticalCenter; width: 2; height: 26; color: Md.primary }
                Icon { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; name: "visibility"; size: 22; color: Md.surfaceVariantInk }
            }
            Row { spacing: 8
                Icon { anchors.verticalCenter: parent.verticalCenter; name: "info"; size: 18; color: Md.surfaceVariantInk }
                Txt { anchors.verticalCenter: parent.verticalCenter; role: "bodySmall"; color: Md.surfaceVariantInk; text: Proto.t("Geht direkt an die Prüfung des Systems, wird nie gespeichert.") } }
            Item {
                width: parent.width; height: 44
                Txt { anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; color: Md.primary; text: "Details" }
                Row { anchors.right: parent.right; spacing: 8
                    Button { variant: "text"; text: Proto.t("Abbrechen"); size: "medium" }
                    Button { variant: "filled"; text: Proto.t("Bestätigen"); size: "medium" } }
            }
        }

        // ---- open with ----
        Dlg {
            icon: "open_in_new"; lobes: 6
            fill: Md.secondaryContainer; ink: Md.secondaryContainerInk
            title: Proto.t("Öffnen mit")
            Rectangle {
                width: parent.width; height: 64; radius: 20
                color: Md.surfaceContainerHighest
                Row { x: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 12
                    Icon { anchors.verticalCenter: parent.verticalCenter; name: "picture_as_pdf"; size: 28; color: Md.error }
                    Column { anchors.verticalCenter: parent.verticalCenter
                        Txt { role: "titleMedium"; text: Proto.t("Dokument.pdf") }
                        Txt { role: "bodySmall"; color: Md.surfaceVariantInk; text: Proto.t("PDF-Dokument") } } }
            }
            Column {
                width: parent.width
                spacing: 4
                Repeater {
                    model: dm.pdfApps.length ? dm.pdfApps : [{ name: Proto.t("Keine App für PDF gefunden"), icon: "" }]
                    Rectangle {
                        required property var modelData
                        required property int index
                        width: parent.width; height: 60
                        radius: index === 0 ? Md.cornerXL : Md.cornerS
                        color: index === 0 ? Md.secondaryContainer : Md.surfaceContainer
                        Row { x: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 14
                            Image { anchors.verticalCenter: parent.verticalCenter; width: 32; height: 32; sourceSize: Qt.size(64, 64); source: modelData.icon ? Quickshell.iconPath(modelData.icon, true) : "" }
                            Txt { anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; text: modelData.name; color: index === 0 ? Md.secondaryContainerInk : Md.surfaceInk } }
                        Icon { visible: index === 0; anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; name: "check"; size: 22; color: Md.secondaryContainerInk }
                    }
                }
            }
            Segmented { width: parent.width; fill: true; value: "always"; options: [{ id: "once", label: Proto.t("Nur diesmal") }, { id: "always", label: Proto.t("Immer für PDF") }] }
            Row { anchors.right: parent.right; spacing: 8
                Button { variant: "text"; text: Proto.t("Abbrechen"); size: "medium" }
                Button { variant: "filled"; text: Proto.t("Öffnen"); size: "medium" } }
        }

        // ---- bluetooth pairing ----
        Dlg {
            icon: "bluetooth"; lobes: 5
            fill: Md.tertiaryContainer; ink: Md.tertiaryContainerInk
            title: Proto.t("Gerät koppeln")
            text: Proto.t("Steht auf dem Gerät dieselbe Zahl?")
            Rectangle {
                width: parent.width; height: 120; radius: 32
                color: Md.surfaceContainerHighest
                Txt { anchors.centerIn: parent; font.pixelSize: 64; font.weight: Font.Bold; font.letterSpacing: 6; text: "482 913" }
            }
            Rectangle {
                width: parent.width; height: 64; radius: 20
                color: Md.surfaceContainer
                Row { x: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 12
                    Icon { anchors.verticalCenter: parent.verticalCenter; name: "headphones"; size: 28; color: Md.tertiary }
                    Column { anchors.verticalCenter: parent.verticalCenter
                        Txt { role: "titleMedium"; text: "Bluetooth-Headset" }
                        Txt { role: "bodySmall"; color: Md.surfaceVariantInk; text: Proto.t("Will sich koppeln") } } }
            }
            Row { anchors.right: parent.right; spacing: 8
                Button { variant: "text"; text: Proto.t("Stimmt nicht"); size: "medium" }
                Button { variant: "filled"; text: Proto.t("Koppeln"); size: "medium" } }
        }
    }
}
