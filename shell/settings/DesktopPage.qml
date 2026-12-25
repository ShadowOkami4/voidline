import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Settings > Styles > Desktop: the chosen style at full size, on your
// wallpaper, with the real bar (and dock) as the shell draws them. Below
// it the style and its variant, the Windows taskbar's size, and the bar's
// colour: neutral, tinted, accent or glass (Config.barTone), and its
// opacity (Config.barOpacity).
ColumnLayout {
    id: page
    spacing: 24

    property string panel: ""
    readonly property var variants: ({
        voidline: [{ id: "small", label: Lang.t("Small") }, { id: "normal", label: Lang.t("Normal") }, { id: "big", label: Lang.t("Large") }],
        windows: [{ id: "taskbar", label: Lang.t("Taskbar") }, { id: "pills", label: Lang.t("Pill groups") }],
        macos: [{ id: "dock", label: Lang.t("Dock") }, { id: "hidden", label: Lang.t("Hidden dock") }]
    })
    function variantOf(style) {
        return style === "voidline" ? (Config.voidSize || "normal") : style === "windows" ? (Config.winVariant === "pills" ? "pills" : "taskbar") : (Config.macDockAutoHide ? "hidden" : "dock")
    }
    function setVariant(style, v) {
        if (style === "voidline") Config.voidSize = v
        else if (style === "windows") Config.winVariant = v
        else Config.macDockAutoHide = v === "hidden"
    }
    readonly property var tones: [
        { id: "neutral", label: Lang.t("Neutral") }, { id: "tinted", label: Lang.t("Tinted") },
        { id: "accent", label: Lang.t("Accent") }, { id: "glass", label: Lang.t("Glass") }
    ]
    readonly property var toneText: ({
        neutral: Lang.t("The style's own surface, calm and without colour."),
        tinted: Lang.t("A touch of your accent colour in the bar."),
        accent: Lang.t("The bar in your primary container, the symbols on it coloured to match."),
        glass: Lang.t("See-through; the wallpaper shimmers through.")
    })

    // ---- the desktop ----
    Rectangle {
        id: frame
        Layout.fillWidth: true
        Layout.preferredHeight: width * 10 / 16
        radius: M3.Md.cornerXL
        color: M3.Md.surfaceContainerLow
        layer.enabled: true
        layer.effect: M3.RoundMask { radius: M3.Md.cornerXL }
        DeskPreview {
            scale: frame.width / 1920
            transformOrigin: Item.TopLeft
            panel: page.panel
            onPanelAsked: which => page.panel = which
        }
    }

    GridLayout {
        id: ctl
        Layout.fillWidth: true
        columns: width >= 1000 ? 2 : 1
        columnSpacing: 24; rowSpacing: 24

        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: 12
            M3.Txt { role: "titleMedium"; text: Lang.t("Style"); color: M3.Md.primary }
            M3.Segmented {
                Layout.fillWidth: true; fill: true
                options: [{ id: "voidline", label: "Voidline" }, { id: "windows", label: "Windows" }, { id: "macos", label: "macOS" }]
                value: Config.style
                onPicked: id => Config.style = id
            }
            M3.Segmented {
                Layout.fillWidth: true; fill: true
                options: page.variants[Config.style] ?? []
                value: page.variantOf(Config.style)
                onPicked: id => page.setVariant(Config.style, id)
            }
            Row {
                spacing: 8
                M3.Chip { icon: "apps"; text: Lang.t("Launcher"); selected: page.panel === "launcher"
                    onClicked: page.panel = page.panel === "launcher" ? "" : "launcher" }
                M3.Chip { icon: "tune"; text: Lang.t("Quick settings"); selected: page.panel === "quick"
                    onClicked: page.panel = page.panel === "quick" ? "" : "quick" }
            }
            M3.Segmented {
                visible: Config.style === "windows"
                Layout.fillWidth: true; fill: true
                options: [{ id: "small", label: Lang.t("Small taskbar") }, { id: "normal", label: Lang.t("Normal") }, { id: "big", label: Lang.t("Large") }]
                value: Style.winSize
                onPicked: id => { Config.winSize = id; Config.winSmall = id === "small" }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: 12
            M3.Txt { role: "titleMedium"; text: Lang.t("Bar colour"); color: M3.Md.primary }
            Row {
                id: toneRow
                Layout.fillWidth: true
                spacing: 8
                Repeater {
                    model: page.tones
                    M3.Interactive {
                        id: tt
                        required property var modelData
                        readonly property bool on: M3.Md.barTone === modelData.id && !M3.Md.barOwnColour
                        readonly property var p: M3.Md.bar(Config.style, modelData.id, -1)
                        width: (toneRow.width - 24) / 4; height: 84
                        restRadius: on ? M3.Md.cornerXL : M3.Md.cornerL; pressedRadius: M3.Md.cornerM
                        color: on ? M3.Md.secondaryContainer : M3.Md.surfaceContainer
                        ink: on ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk
                        onClicked: { Config.barTone = modelData.id; Config.barTint = "" }
                        // a strip of the bar in that tone
                        Rectangle {
                            x: 12; y: 12; width: parent.width - 24; height: 26; radius: 13
                            color: M3.Md.alpha(tt.p.bg, tt.p.a)
                            border.width: 1; border.color: M3.Md.alpha(tt.p.line, 0.8)
                            Row { anchors.centerIn: parent; spacing: 6
                                Rectangle { width: 16; height: 8; radius: 4; color: M3.Md.primary; anchors.verticalCenter: parent.verticalCenter }
                                Rectangle { width: 8; height: 8; radius: 4; color: M3.Md.alpha(tt.p.inkVar, 0.6); anchors.verticalCenter: parent.verticalCenter }
                                M3.Txt { role: "labelSmall"; text: "18:42"; color: tt.p.ink } }
                        }
                        M3.Txt { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 12 }
                            role: "labelLarge"; text: tt.modelData.label; color: tt.on ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk }
                    }
                }
            }
            M3.Txt {
                Layout.fillWidth: true
                role: "bodySmall"; color: M3.Md.surfaceVariantInk; wrapMode: Text.WordWrap
                text: M3.Md.barOwnColour ? Lang.t("Your own colour %1 is in use; a tone above replaces it.").arg(Config.barTint) : page.toneText[M3.Md.barTone]
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 16
                M3.Txt { role: "labelLarge"; text: Lang.t("Opacity"); Layout.preferredWidth: 90 }
                M3.Slider {
                    Layout.fillWidth: true
                    value: M3.Md.barPal.a
                    labelOf: v => Math.round(v * 100) + " %"
                    onMoved: v => Config.barOpacity = Math.round(v * 100)
                }
                M3.IconButton {
                    visible: Config.barOpacity >= 0
                    icon: "restart_alt"
                    tip: Lang.t("The style's own opacity")
                    onClicked: Config.barOpacity = -1
                }
            }
        }
    }
}
