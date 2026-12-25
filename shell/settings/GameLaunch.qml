import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

ColumnLayout {
    id: root
    spacing: 24
    property bool useGamemode: false
    property bool useMangohud: false
    property bool useGamescope: false
    property bool useLsfg: false
    property int multiplier: 2
    // The Games page builds launch options itself; it shows only the Lossless part.
    property bool showGenerator: true
    readonly property bool lsfgReady: Games.tools.lsfg === true && Games.lsfgVersion === 2 && Games.losslessDll.length > 0
    function quote(value) { return "'" + String(value).replace(/'/g, "'\\''") + "'" }
    readonly property string options: {
        const parts = []
        if (useGamemode && Games.tools.gamemode) parts.push("gamemoderun")
        if (useGamescope && Games.tools.gamescope) parts.push("gamescope", "-f", "--")
        if (useLsfg && lsfgReady) parts.push("env", "LSFGVK_ENV=1", "LSFGVK_MULTIPLIER=" + multiplier, "LSFGVK_DLL_PATH=" + quote(Games.losslessDll))
        if (useMangohud && Games.tools.mangohud) parts.push("mangohud")
        parts.push("%command%")
        return parts.join(" ")
    }

    SegGroup {
        title: Lang.t("Lossless Scaling")
        SegItem {
            icon: "check_circle"
            hue: 3
            lobes: 5
            title: Games.losslessDll ? Lang.t("Lossless Scaling found") : Lang.t("Is Lossless Scaling installed?")
            description: Games.losslessDll
                ? Lang.t("Compatible DLL found. LSFG-VK 2 requires the lsfg-vk branch in Steam.")
                : Lang.t("Install your copy of Lossless Scaling in Steam and select its lsfg-vk beta branch. Then check again or enter the path to lsfg-vk.dll.")
            IconBtn { icon: "open_in_new"; label: Lang.t("Open Lossless Scaling in Steam"); onClicked: Apps.openUrl("steam://nav/games/details/993090") }
            extra: ColumnLayout {
                Layout.fillWidth: true
                RowLayout {
                    Layout.fillWidth: true
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 44
                        radius: Theme.cornerM
                        color: M3.Md.surfaceContainerHigh
                        TextInput {
                            id: dllPath
                            anchors.fill: parent
                            anchors.margins: 12
                            color: M3.Md.surfaceInk
                            selectByMouse: true
                            clip: true
                            Accessible.name: Lang.t("Optional path to lsfg-vk.dll")
                            onAccepted: Games.checkTools(text)
                            Label { visible: !dllPath.text && !dllPath.activeFocus; text: Lang.t("Optional path to lsfg-vk.dll"); color: M3.Md.surfaceVariantInk }
                        }
                    }
                    IconBtn { icon: "refresh"; label: Lang.t("Check again"); onClicked: Games.checkTools(dllPath.text) }
                    IconBtn {
                        visible: Games.tools.lsfgui === true
                        icon: "tune"; label: Lang.t("Configure LSFG-VK")
                        onClicked: Quickshell.execDetached(["lsfg-vk-ui"])
                    }
                }
                Label {
                    visible: Games.toolError.length > 0
                    Layout.fillWidth: true
                    text: Games.toolError
                    wrapMode: Text.Wrap
                    color: M3.Md.surfaceVariantInk
                }
            }
        }
    }

    SegGroup {
        visible: root.showGenerator
        title: Lang.t("Steam launch option generator")
        Repeater {
            model: [
                {key: "gamemode", title: "GameMode", icon: "speed"},
                {key: "mangohud", title: "MangoHud", icon: "monitoring"},
                {key: "gamescope", title: "Gamescope", icon: "fit_screen"},
                {key: "lsfg", title: "LSFG-VK", icon: "animation"}
            ]
            SegItem {
                required property var modelData
                required property int index
                icon: modelData.icon
                hue: index + 1
                lobes: [8, 4, 5, 6][index]
                title: modelData.title
                enabled: modelData.key === "lsfg" ? root.lsfgReady : Games.tools[modelData.key] === true
                opacity: enabled ? 1 : 0.55
                description: modelData.key === "lsfg" && !root.lsfgReady ? Lang.t("Requires LSFG-VK 2 and a compatible Lossless Scaling DLL.") : ""
                Toggle {
                    checked: [root.useGamemode, root.useMangohud, root.useGamescope, root.useLsfg][index]
                    onToggled: value => {
                        if (index === 0) root.useGamemode = value
                        else if (index === 1) root.useMangohud = value
                        else if (index === 2) root.useGamescope = value
                        else root.useLsfg = value
                    }
                }
            }
        }
        SegItem {
            visible: root.useLsfg && root.lsfgReady
            icon: "fast_forward"; hue: 4; lobes: 8
            title: Lang.t("Frame multiplier")
            Choice {
                options: [{value: 2, label: "2×"}, {value: 3, label: "3×"}, {value: 4, label: "4×"}]
                value: root.multiplier
                onPicked: v => root.multiplier = v
            }
        }
        SegItem {
            icon: "terminal"; hue: 2; lobes: 4
            title: Lang.t("Launch options")
            description: Lang.t("Copy into the game's Steam Properties → Launch Options. These tools were detected on the host. Flatpak Steam needs tools inside its sandbox. Gamescope opens fullscreen.")
            IconBtn { icon: "content_copy"; label: Lang.t("Copy launch options"); onClicked: Quickshell.clipboardText = root.options }
            extra: Label {
                Layout.fillWidth: true
                wrapMode: Text.WrapAnywhere
                text: root.options
                font.family: "monospace"
            }
        }
    }
}
