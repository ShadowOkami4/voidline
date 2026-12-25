import QtQuick

// Styles: a hero carousel of the three styles (the chosen one large, the
// others narrow and cropped, as Material's multi-browse carousel), the
// variant and colour intensity below it, and in wide windows a supporting
// pane with the colour scheme the intensity produces.
Scroller {
    id: page
    maxWidth: 1400
    readonly property bool wide: bodyWidth >= 980
    readonly property var styles: [
        { id: "voidline", name: "Voidline", text: "Leiste oben, die als schmaler Rahmen um den Bildschirm weiterläuft." },
        { id: "windows", name: "Windows", text: "Taskleiste unten mit Start, Apps und Uhr." },
        { id: "macos", name: "macOS", text: "Menüleiste oben, schwebendes Dock unten." }
    ]
    readonly property var variants: ({
        voidline: [{ id: "small", label: "Klein", icon: "text_decrease" }, { id: "normal", label: "Normal", icon: "text_fields" }, { id: "big", label: "Groß", icon: "text_increase" }],
        windows: [{ id: "taskbar", label: "Taskleiste", icon: "call_to_action" }, { id: "pills", label: "Pill-Gruppen", icon: "view_week" }],
        macos: [{ id: "dock", label: "Dock sichtbar", icon: "dock_to_bottom" }, { id: "hidden", label: "Dock ausblenden", icon: "expand_more" }]
    })
    readonly property var current: styles.find(s => s.id === Proto.style)

    Column {
        width: parent.width
        spacing: 32

        // ---- carousel ----
        Row {
            id: carousel
            width: parent.width
            height: Math.min(440, Math.max(260, width * 0.38))
            spacing: 8
            readonly property real big: Math.min(width * 0.62, (height - 72) * 1.6 + 16)
            readonly property real small: (width - big - spacing * 2) / 2
            Repeater {
                id: items
                model: page.styles
                Interactive {
                    id: item
                    required property var modelData
                    required property int index
                    readonly property bool chosen: Proto.style === modelData.id
                    width: chosen ? carousel.big : carousel.small
                    height: carousel.height
                    restRadius: Md.cornerXL
                    pressedRadius: Md.cornerXL
                    color: chosen ? Md.surfaceContainerHigh : Md.surfaceContainer
                    ink: Md.surfaceInk
                    Behavior on width { NumberAnimation { duration: Md.long2; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
                    onClicked: Proto.style = modelData.id
                    Keys.onLeftPressed: if (index > 0) items.itemAt(index - 1).forceActiveFocus()
                    Keys.onRightPressed: if (index < 2) items.itemAt(index + 1).forceActiveFocus()
                    // The preview on top (inset, rounded), the name below it,
                    // so nothing covers the bar, the taskbar or the dock.
                    Item {
                        id: crop
                        x: 8; y: 8
                        width: parent.width - 16
                        height: parent.height - 16 - 56
                        layer.enabled: true
                        layer.effect: RoundMask { radius: item.radius - 8 }
                        clip: true
                        // Full size, cropped at the sides when the card is narrow.
                        StylePreview {
                            anchors.centerIn: parent
                            width: crop.height * 1.6
                            height: width * 10 / 16
                            radius: 0
                            style: item.modelData.id
                            variant: Proto.variantOf(item.modelData.id)
                            layer.enabled: false
                        }
                    }
                    Row {
                        anchors { left: parent.left; leftMargin: 20; bottom: parent.bottom; bottomMargin: 8 }
                        height: 56
                        spacing: 12
                        Txt {
                            anchors.verticalCenter: parent.verticalCenter
                            role: item.chosen ? "titleLarge" : "titleMedium"
                            emphasized: item.chosen
                            text: item.modelData.name
                            color: item.chosen ? Md.surfaceInk : Md.surfaceVariantInk
                        }
                        Rectangle {
                            visible: item.chosen
                            anchors.verticalCenter: parent.verticalCenter
                            width: chosenRow.implicitWidth + 20; height: 28; radius: 14
                            color: Md.primary
                            Row { id: chosenRow; anchors.centerIn: parent; spacing: 4
                                Icon { name: "check"; size: 16; color: Md.primaryInk; anchors.verticalCenter: parent.verticalCenter }
                                Txt { role: "labelLarge"; text: "Aktiv"; color: Md.primaryInk; anchors.verticalCenter: parent.verticalCenter } }
                        }
                    }
                }
            }
        }

        Grid {
            id: split
            width: parent.width
            columns: page.wide ? 2 : 1
            columnSpacing: 24
            rowSpacing: 32
            readonly property real side: page.wide ? Math.min(420, (width - columnSpacing) * 0.4) : width
            readonly property real main: page.wide ? width - columnSpacing - side : width

            Column {
                width: split.main
                spacing: 32

                Column {
                    width: parent.width
                    spacing: 16
                    Column {
                        width: parent.width
                        Txt { role: "headlineSmall"; text: page.current.name }
                        Txt { width: parent.width; role: "bodyMedium"; color: Md.surfaceVariantInk; text: page.current.text }
                    }
                    Segmented {
                        width: parent.width
                        fill: true
                        options: page.variants[Proto.style]
                        value: Proto.variantOf(Proto.style)
                        onPicked: id => Proto.setVariant(Proto.style, id)
                    }
                    Txt {
                        width: parent.width; role: "bodySmall"; color: Md.surfaceVariantInk; wrapMode: Text.WordWrap
                        lineHeightMode: Text.ProportionalHeight; lineHeight: 1.1
                        text: Proto.style === "voidline"
                            ? "Größe der Leiste: Uhr links, App-Menü und Arbeitsflächen mittig, Symbole rechts. Der Rahmen bleibt gleich schmal."
                            : Proto.style === "windows" && Proto.variantOf("windows") === "pills"
                            ? "Pill-Gruppen: Arbeitsflächen links, Start und Apps mittig, Symbole und Uhr rechts."
                            : "Die Vorschau nutzt dein Hintergrundbild unverändert und die Palette bei der gewählten Intensität."
                    }
                    Row {
                        spacing: 8
                        Button { icon: "desktop_windows"; text: "Desktop ansehen"; onClicked: Proto.page = "desktop" }
                        Button { variant: "tonal"; icon: "waving_hand"; text: "Bildschirme der Shell"; onClicked: Proto.page = "screens" }
                        Button { variant: "tonal"; icon: "palette"; text: "Farbe der Leiste: " + ({ neutral: "Neutral", tinted: "Getönt", accent: "Akzent", glass: "Glas" })[Proto.barTone]; onClicked: Proto.page = "desktop" }
                    }
                }

                Column {
                    width: parent.width
                    spacing: 8
                    Item {
                        width: parent.width; height: 32
                        Txt { x: 16; anchors.verticalCenter: parent.verticalCenter; role: "titleSmall"; text: "Farbintensität"; color: Md.primary }
                        Txt { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; text: Proto.intensityName(Proto.intensity); color: Md.surfaceVariantInk }
                    }
                    Rectangle {
                        width: parent.width
                        height: sl.height + names.height + 40
                        radius: Md.cornerL
                        color: Md.surfaceContainer
                        Slider {
                            id: sl
                            x: 20; y: 24
                            width: parent.width - 40
                            value: Proto.intensity
                            stops: 5
                            labelOf: v => Proto.intensityName(v) + " · " + Math.round(v * 100) + " %"
                            onMoved: v => Proto.intensity = v
                        }
                        Row {
                            id: names
                            anchors { left: sl.left; right: sl.right; top: sl.bottom; topMargin: 4 }
                            Repeater {
                                model: ["Dezent", "Sanft", "Standard", "Satt", "Kräftig"]
                                Txt {
                                    required property int index
                                    required property string modelData
                                    width: names.width / 5
                                    horizontalAlignment: index === 0 ? Text.AlignLeft : index === 4 ? Text.AlignRight : Text.AlignHCenter
                                    role: "labelMedium"; text: modelData
                                    readonly property bool near: Math.abs(index / 4 - Proto.intensity) < 0.13
                                    emphasized: near
                                    color: near ? Md.primary : Md.surfaceVariantInk
                                }
                            }
                        }
                    }
                }

                ListGroup {
                    width: parent.width
                    title: "Darstellung"
                    ListItem { icon: "dark_mode"; accent: 4; headline: "Dunkles Design"; supporting: "Hell oder dunkel, für die ganze Shell"; toggle: true; checked: Proto.dark; onClicked: Proto.dark = !Proto.dark }
                    ListItem { icon: "palette"; accent: 2; lobes: 5; headline: "Akzentfarbe und Hintergrund"; supporting: "Auf der Seite Hintergrund & Farben"; chevron: true; onClicked: Proto.page = "colours" }
                }
            }

            // ---- supporting pane: the scheme at this intensity ----
            Card {
                width: split.side
                height: scheme.height + 48
                variant: "low"
                Column {
                    id: scheme
                    x: 24; y: 24
                    width: parent.width - 48
                    spacing: 16
                    Column {
                        width: parent.width
                        Txt { role: "titleMedium"; text: "Farbschema" }
                        Txt { width: parent.width; role: "bodySmall"; color: Md.surfaceVariantInk; text: "Aus deiner Akzentfarbe, bei " + Proto.intensityName(Proto.intensity).toLowerCase() + "er Intensität" }
                    }
                    Grid {
                        width: parent.width
                        columns: 3
                        spacing: 8
                        Repeater {
                            model: [
                                { n: "Primary", c: Md.primary, i: Md.primaryInk },
                                { n: "Secondary", c: Md.secondary, i: Md.secondaryInk },
                                { n: "Tertiary", c: Md.tertiary, i: Md.tertiaryInk },
                                { n: "Container", c: Md.primaryContainer, i: Md.primaryContainerInk },
                                { n: "Container", c: Md.secondaryContainer, i: Md.secondaryContainerInk },
                                { n: "Container", c: Md.tertiaryContainer, i: Md.tertiaryContainerInk }
                            ]
                            Rectangle {
                                required property var modelData
                                width: (scheme.width - 16) / 3; height: 72
                                radius: Md.cornerM
                                color: modelData.c
                                Txt { x: 10; y: 8; role: "labelMedium"; text: modelData.n; color: modelData.i }
                                Txt { x: 10; anchors.bottom: parent.bottom; anchors.bottomMargin: 6; role: "labelSmall"; text: String(modelData.c).toUpperCase(); color: modelData.i; opacity: 0.8 }
                            }
                        }
                    }
                    Txt { role: "labelLarge"; text: "Flächen"; color: Md.surfaceVariantInk }
                    Row {
                        width: parent.width
                        Repeater {
                            model: [Md.surfaceContainerLowest, Md.surface, Md.surfaceContainerLow, Md.surfaceContainer, Md.surfaceContainerHigh, Md.surfaceContainerHighest]
                            Rectangle {
                                required property color modelData
                                required property int index
                                width: scheme.width / 6; height: 48
                                color: modelData
                                topLeftRadius: index === 0 ? Md.cornerM : 0; bottomLeftRadius: index === 0 ? Md.cornerM : 0
                                topRightRadius: index === 5 ? Md.cornerM : 0; bottomRightRadius: index === 5 ? Md.cornerM : 0
                                border.width: 1; border.color: Md.outlineVariant
                            }
                        }
                    }
                    Row {
                        spacing: 8
                        Button { text: "Button"; icon: "add" }
                        Button { variant: "tonal"; text: "Tonal" }
                        Switch { checked: true; interactive: false; anchors.verticalCenter: parent.verticalCenter }
                    }
                }
            }
        }
    }
}
