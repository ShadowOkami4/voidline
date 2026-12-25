import QtQuick

// Desktop: the chosen style at full size, with what shapes it – the style,
// its variant, the bar's colour (Config.barTint) and how see-through it is
// (Config.barOpacity), and on Windows the taskbar size (Config.winSize).
Scroller {
    id: page
    maxWidth: 1600
    readonly property var tones: [
        { id: "neutral", label: "Neutral", icon: "contrast" },
        { id: "tinted", label: "Getönt", icon: "water_drop" },
        { id: "accent", label: "Akzent", icon: "palette" },
        { id: "glass", label: "Glas", icon: "blur_on" }
    ]
    readonly property var variants: ({
        voidline: [{ id: "small", label: "Klein" }, { id: "normal", label: "Normal" }, { id: "big", label: "Groß" }],
        windows: [{ id: "taskbar", label: "Taskleiste" }, { id: "pills", label: "Pill-Gruppen" }],
        macos: [{ id: "dock", label: "Dock sichtbar" }, { id: "hidden", label: "Dock ausblenden" }]
    })
    readonly property var toneText: ({
        neutral: "Die Fläche des Styles, ruhig und ohne Farbe.",
        tinted: "Ein Hauch deiner Akzentfarbe in der Leiste.",
        accent: "Die Leiste in deinem Primär-Container, Symbole darauf passend eingefärbt.",
        glass: "Durchscheinend; der Hintergrund schimmert durch."
    })

    Column {
        width: parent.width
        spacing: 24

        // the desktop
        Rectangle {
            id: frame
            width: parent.width
            height: width * 10 / 16
            radius: Md.cornerXL
            color: Md.surfaceContainerLow
            layer.enabled: true
            layer.effect: RoundMask { radius: Md.cornerXL }
            DesktopMock {
                width: 1920; height: 1200
                scale: frame.width / 1920
                transformOrigin: Item.TopLeft
                style: Proto.style
                variant: Proto.variantOf(Proto.style)
            }
        }

        Grid {
            id: ctl
            width: parent.width
            columns: page.bodyWidth >= 1000 ? 2 : 1
            columnSpacing: 24; rowSpacing: 24
            readonly property real colW: columns === 2 ? (width - columnSpacing) / 2 : width

            Column {
                width: ctl.colW
                spacing: 12
                Txt { role: "titleMedium"; text: "Style"; color: Md.primary }
                Segmented { width: parent.width; fill: true
                    options: [{ id: "voidline", label: "Voidline" }, { id: "windows", label: "Windows" }, { id: "macos", label: "macOS" }]
                    value: Proto.style; onPicked: id => Proto.style = id }
                Segmented { width: parent.width; fill: true
                    options: page.variants[Proto.style]
                    value: Proto.variantOf(Proto.style); onPicked: id => Proto.setVariant(Proto.style, id) }
                Row {
                    spacing: 8
                    Chip { icon: "apps"; text: "Starter"; selected: Proto.deskPanel === "launcher"
                        onClicked: Proto.deskPanel = Proto.deskPanel === "launcher" ? "" : "launcher" }
                    Chip { icon: "tune"; text: "Schnelleinstellungen"; selected: Proto.deskPanel === "quick"
                        onClicked: Proto.deskPanel = Proto.deskPanel === "quick" ? "" : "quick" }
                }
                Segmented { visible: Proto.style === "windows"; width: parent.width; fill: true
                    options: [{ id: "small", label: "Kleine Taskleiste" }, { id: "normal", label: "Normal" }, { id: "big", label: "Groß" }]
                    value: Proto.winSize; onPicked: id => Proto.winSize = id }
            }
            Column {
                width: ctl.colW
                spacing: 12
                Txt { role: "titleMedium"; text: "Farbe der Leiste"; color: Md.primary }
                Row {
                    width: parent.width; spacing: 8
                    Repeater {
                        model: page.tones
                        Interactive {
                            id: tt
                            required property var modelData
                            readonly property bool on: Proto.barTone === modelData.id
                            readonly property var p: Md.bar(Proto.style, modelData.id, -1)
                            width: (parent.width - 24) / 4; height: 84
                            restRadius: on ? Md.cornerXL : Md.cornerL; pressedRadius: Md.cornerM
                            color: on ? Md.secondaryContainer : Md.surfaceContainer
                            onClicked: Proto.barTone = modelData.id
                            // a strip of the bar in that tone
                            Rectangle {
                                x: 12; y: 12; width: parent.width - 24; height: 26; radius: 13
                                color: Md.alpha(tt.p.bg, tt.p.a)
                                border.width: 1; border.color: Md.alpha(tt.p.line, 0.8)
                                Row { anchors.centerIn: parent; spacing: 6
                                    Rectangle { width: 16; height: 8; radius: 4; color: Md.primary; anchors.verticalCenter: parent.verticalCenter }
                                    Rectangle { width: 8; height: 8; radius: 4; color: Md.alpha(tt.p.inkVar, 0.6); anchors.verticalCenter: parent.verticalCenter }
                                    Txt { role: "labelSmall"; text: "18:42"; color: tt.p.ink } }
                            }
                            Txt { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 12 }
                                role: "labelLarge"; text: tt.modelData.label; color: tt.on ? Md.secondaryContainerInk : Md.surfaceInk }
                        }
                    }
                }
                Txt { width: parent.width; role: "bodySmall"; color: Md.surfaceVariantInk; wrapMode: Text.WordWrap; text: page.toneText[Proto.barTone] }
                Row {
                    spacing: 16
                    Txt { role: "labelLarge"; text: "Deckkraft"; width: 90; anchors.verticalCenter: parent.verticalCenter }
                    Slider { width: ctl.colW - 106; anchors.verticalCenter: parent.verticalCenter
                        value: Proto.barAlpha < 0 ? Md.bar(Proto.style, Proto.barTone, -1).a : Proto.barAlpha
                        labelOf: v => Math.round(v * 100) + " %"
                        onMoved: v => Proto.barAlpha = v }
                }
            }
        }
    }
}
