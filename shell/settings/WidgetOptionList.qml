import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// The editor of a widget's options, shared by the desktop, the bar and the
// lock screen: one row per option (switch, choice, slider, colour), with the
// icon, shape and spacing of the other settings pages. `list` is what
// Widgets.optionsOf gives, `values` the current ones; `changed(key, value)`
// is emitted for every edit.
SegGroup {
    id: optionList
    // Colours offered besides the theme's and one of its own.
    property var swatches: ["#ff4d8d", "#ff7a45", "#f5c542", "#4cd97b", "#2ec5d3", "#4d8dff", "#8e6bff", "#9aa0a6"]
    property var list: []
    property var values: ({})
    signal changed(string key, var value)
    visible: list.length > 0
    Repeater {
        model: optionList.list
        SegItem {
            id: option
            required property var modelData
            required property int index
            readonly property var value: optionList.values[modelData.key]
            readonly property var choices: modelData.choices || []
            readonly property bool compact: width < 600 || choices.length > 3
                || choices.some(c => String(c.label).length > 10)
            property bool picking: false
            title: modelData.label
            description: modelData.hint || ""
            icon: ({ alignment: "format_align_left", date: "calendar_today", seconds: "timer",
                zones: "public", forecast: "partly_cloudy_day", look: "layers", tone: "palette",
                accent: "colorize", corners: "rounded_corner", size: "aspect_ratio",
                locked: "lock", outline: "border_outer", zone: "toolbar", mic: "mic", memory: "memory",
                cpu: "developer_board", heat: "thermostat", uptime: "schedule", artist: "artist",
                progress: "linear_scale", days: "date_range", text: "title", scroll: "swap_horiz",
                hide: "visibility_off", wheel: "mouse", click: "touch_app", artBack: "image",
                pool: "blur_on", hideTitles: "visibility_off", empty: "notifications_off",
                colour: "palette", length: "straighten", line: "graphic_eq", lyrics: "lyrics", cardLine: "graphic_eq", cardLyrics: "lyrics", liquidGlass: "water_drop", glassTint: "opacity" })[modelData.key] || "tune"
            hue: index % 4
            lobes: [5, 8, 0, 4][index % 4]
            clickable: modelData.type === "bool"
            onClicked: optionList.changed(modelData.key, !value)
            Row {
                Row {
                    visible: option.modelData.type === "scale"
                    spacing: 10
                    // A discrete slider: one stop per quarter, 50 % to 300 %.
                    readonly property var steps: Widgets.sizeSteps
                    readonly property real now: Widgets.sizeStep(option.value ?? 1)
                    M3.Slider {
                        id: sizer
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(140, Math.min(280, option.width - 230))
                        trackHeight: 24
                        stops: parent.steps.length
                        step: 1 / (parent.steps.length - 1)
                        value: parent.visible ? parent.steps.indexOf(parent.now) / (parent.steps.length - 1) : 0
                        labelOf: v => Math.round(parent.steps[Math.round(v * (parent.steps.length - 1))] * 100) + " %"
                        Accessible.role: Accessible.Slider
                        Accessible.name: option.title + " " + percent.text
                        onMoved: v => {
                            const size = parent.steps[Math.round(v * (parent.steps.length - 1))]
                            if (size !== option.value) optionList.changed(option.modelData.key, size)
                        }
                    }
                    M3.Txt {
                        id: percent
                        width: 56
                        anchors.verticalCenter: parent.verticalCenter
                        horizontalAlignment: Text.AlignRight
                        role: "labelLarge"
                        emphasized: true
                        text: parent.visible ? Math.round(parent.now * 100) + " %" : ""
                    }
                }
                Toggle {
                    visible: option.clickable
                    checked: option.value === true
                    label: option.title
                    onToggled: v => optionList.changed(option.modelData.key, v)
                }
                Choice {
                    visible: option.modelData.type === "choice" && !option.compact
                    segmentWidth: 102
                    value: option.value
                    options: option.choices
                    onPicked: v => optionList.changed(option.modelData.key, v)
                }
                Dropdown {
                    visible: option.modelData.type === "choice" && option.compact
                    width: Math.min(210, option.width * 0.42)
                    value: option.value
                    options: option.choices
                    onPicked: v => optionList.changed(option.modelData.key, v)
                }
            }
            extra: ColumnLayout {
                Layout.fillWidth: true
                visible: option.modelData.type === "colour"
                spacing: 16
                // Colours: the theme's, a few to pick, or one of its own.
                Flow {
                    Layout.fillWidth: true
                    visible: option.modelData.type === "colour"
                    spacing: width < 390 ? 6 : 10
                    Repeater {
                        model: ["theme"].concat(optionList.swatches)
                        Pressable {
                            id: swatch
                            required property string modelData
                            readonly property bool on: option.value === modelData && !option.picking
                            width: 30
                            height: 30
                            restRadius: on ? Theme.cornerS : 15
                            color: modelData === "theme" ? M3.Md.primary : modelData
                            label: modelData === "theme" ? Lang.t("Theme") : modelData
                            role: Accessible.RadioButton
                            checkable: true
                            selected: on
                            onClicked: { option.picking = false; optionList.changed(option.modelData.key, modelData) }
                            Rectangle { anchors.fill: parent; anchors.margins: -3; radius: parent.radius + 3; color: "transparent"; border.width: swatch.on ? 2 : 0; border.color: M3.Md.surfaceInk }
                            MIcon { visible: swatch.modelData === "theme"; anchors.centerIn: parent; icon: "auto_awesome"; size: 16; filled: true; color: M3.Md.primaryInk }
                        }
                    }
                    // A colour of its own.
                    Pressable {
                        id: ownSwatch
                        readonly property bool own: typeof option.value === "string" && option.value.startsWith("#") && !optionList.swatches.includes(option.value)
                        width: 30
                        height: 30
                        restRadius: own || option.picking ? Theme.cornerS : 15
                        color: own ? option.value : M3.Md.surfaceContainerHigh
                        label: Lang.t("Own colour")
                        onClicked: option.picking = !option.picking
                        Rectangle { anchors.fill: parent; anchors.margins: -3; radius: parent.radius + 3; color: "transparent"; border.width: ownSwatch.own || option.picking ? 2 : 0; border.color: M3.Md.surfaceInk }
                        MIcon { anchors.centerIn: parent; icon: option.picking ? "expand_less" : "colorize"; size: 16; color: ownSwatch.own ? M3.Md.surfaceInk : M3.Md.surfaceVariantInk }
                    }
                }
                ColourEdit {
                    visible: option.picking
                    Layout.fillWidth: true
                    value: typeof option.value === "string" && option.value.startsWith("#") ? option.value : "#8e6bff"
                    onEdited: v => optionList.changed(option.modelData.key, v)
                }
            }
        }
    }
}
