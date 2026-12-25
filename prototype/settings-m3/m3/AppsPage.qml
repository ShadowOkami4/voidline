import Quickshell
import QtQuick
import qs.core
import qs.services
import qs.widgets

// Apps: installing, the default apps, the start menu and autostart were four
// pages; here they are one, with the search to find and install on top and
// four tabs below. The installed apps and default apps are read from this
// PC; installing, hiding and every switch are simulated.
Scroller {
    id: page
    maxWidth: 1200
    readonly property bool wide: bodyWidth >= 860
    property string tab: "install"
    property string query: ""
    property var hidden: []
    function entry(id) { return Apps.all.find(e => e.id === id || e.id === id + ".desktop") || Apps.all.find(e => e.id.toLowerCase().includes(String(id).toLowerCase())) || null }
    function iconOf(id) { const e = entry(id); return e && e.icon ? Quickshell.iconPath(e.icon, true) : "" }
    readonly property var defaults: [
        { role: "Browser", sym: "language", id: "firefox" },
        { role: "Dateien", sym: "folder", id: "org.gnome.Nautilus" },
        { role: "Terminal", sym: "terminal", id: Config.terminal || "kitty" },
        { role: "Texte", sym: "description", id: "org.neovim.nvim" },
        { role: "Videos", sym: "movie", id: "mpv" },
        { role: "Musik", sym: "music_note", id: "mpv" },
        { role: "Bilder", sym: "image", id: "firefox" },
        { role: "PDF", sym: "picture_as_pdf", id: "firefox" },
        { role: "E-Mail", sym: "mail", id: "firefox" }
    ]
    readonly property var found: {
        const q = query.trim().toLowerCase()
        const all = Apps.all.filter(e => !e.noDisplay)
        return (q ? all.filter(e => e.name.toLowerCase().includes(q)) : all).slice().sort((a, b) => a.name.localeCompare(b.name))
    }
    property var autostart: [
        { name: "StreamController", icon: "", on: true, bg: true },
        { name: "Voidline-Hintergrund", icon: "", on: true, bg: true }
    ]

    Column {
        width: parent.width
        spacing: 24

        Hero {
            width: parent.width
            icon: "apps"
            label: Apps.all.filter(e => !e.noDisplay).length + " Apps auf diesem PC"
            big: "Apps finden"
            text: "Aus den Arch-Paketen und Flathub. 12 Updates sind bereit."
            sideWidth: 0.55
            slotHeight: 120
            Column {
                anchors.fill: parent
                spacing: 12
                SearchBar { width: parent.width; placeholder: "App suchen oder installieren"; onTextChanged: { page.query = text; page.tab = "installed" } }
                Row {
                    spacing: 8
                    Button { variant: "filled"; icon: "system_update"; text: "Alles aktualisieren"; onClicked: page.Window.window.snack("Im Prototyp wird nichts aktualisiert") }
                    Button { variant: "tonal"; icon: "history"; text: "Verlauf" }
                }
            }
        }

        Segmented {
            width: parent.width; fill: true
            value: page.tab
            onPicked: id => page.tab = id
            options: [{ id: "install", label: "Entdecken", icon: "explore" }, { id: "installed", label: "Installiert", icon: "inventory_2" },
                      { id: "defaults", label: "Standard", icon: "star" }, { id: "menu", label: "Startmenü", icon: "list_alt" }, { id: "auto", label: "Autostart", icon: "rocket_launch" }]
        }

        // ---- discover ----
        Grid {
            id: disc
            visible: page.tab === "install"
            width: parent.width
            columns: page.wide ? 3 : 1
            spacing: 12
            Repeater {
                model: [
                    { t: "Zum Spielen", s: "Heroic, Lutris, ProtonUp-Qt, Bottles", i: "sports_esports", v: "tertiary" },
                    { t: "Kreativ", s: "Krita, Blender, Kdenlive, Aseprite", i: "brush", v: "secondary" },
                    { t: "Büro", s: "LibreOffice, Obsidian, Thunderbird", i: "work", v: "primary" }
                ]
                Card {
                    id: dc
                    required property var modelData
                    width: (disc.width - disc.spacing * (disc.columns - 1)) / disc.columns
                    height: 168
                    variant: modelData.v
                    Blob { x: 20; y: 20; size: 56; lobes: 9; fill: Md.alpha(dc.ink, 0.15)
                        Icon { anchors.centerIn: parent; size: 28; name: dc.modelData.i; filled: true; color: dc.ink } }
                    Column {
                        x: 20; anchors.bottom: parent.bottom; anchors.bottomMargin: 20; width: parent.width - 40
                        Txt { role: "titleLarge"; emphasized: true; text: dc.modelData.t; color: dc.ink }
                        Txt { width: parent.width; role: "bodyMedium"; text: dc.modelData.s; color: dc.ink; opacity: 0.85; elide: Text.ElideRight }
                    }
                }
            }
        }
        ListGroup {
            visible: page.tab === "install"
            width: parent.width
            title: "Updates"
            action: "Alle 12 anzeigen"
            ListItem { icon: "deployed_code_update"; accent: 0; lobes: 8; headline: "Systempakete"; supporting: "9 Pakete · 412 MB · darunter linux-zen und mesa"; chevron: true }
            ListItem { icon: "package_2"; accent: 2; lobes: 5; headline: "Flatpak"; supporting: "3 Apps · 88 MB"; chevron: true }
        }

        // ---- installed ----
        Column {
            visible: page.tab === "installed"
            width: parent.width
            spacing: 2
            Txt { x: 16; bottomPadding: 8; role: "labelLarge"; color: Md.surfaceVariantInk; text: page.found.length + (page.query ? " gefunden für „" + page.query + "“" : " Apps") }
            Repeater {
                model: page.found.slice(0, 12)
                Rectangle {
                    id: ir
                    required property var modelData
                    required property int index
                    width: parent.width; height: 64
                    topLeftRadius: index === 0 ? Md.cornerL : Md.cornerXS; topRightRadius: topLeftRadius
                    bottomLeftRadius: index === Math.min(11, page.found.length - 1) ? Md.cornerL : Md.cornerXS; bottomRightRadius: bottomLeftRadius
                    color: Md.surfaceContainer
                    Image { x: 16; anchors.verticalCenter: parent.verticalCenter; width: 36; height: 36; sourceSize: Qt.size(72, 72)
                        source: ir.modelData.icon ? Quickshell.iconPath(ir.modelData.icon, true) : "" }
                    Column {
                        x: 68; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 68 - 200
                        Txt { width: parent.width; role: "bodyLarge"; text: ir.modelData.name; elide: Text.ElideRight }
                        Txt { width: parent.width; role: "bodySmall"; color: Md.surfaceVariantInk; text: ir.modelData.comment || ir.modelData.genericName || ""; elide: Text.ElideRight; visible: text !== "" }
                    }
                    Row {
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        spacing: 4
                        IconButton { icon: "open_in_new"; tip: "Öffnen" }
                        IconButton { icon: "delete"; tip: "Entfernen"; onClicked: page.Window.window.snack("Im Prototyp wird nichts entfernt") }
                    }
                }
            }
        }

        // ---- default apps ----
        Grid {
            id: defs
            visible: page.tab === "defaults"
            width: parent.width
            columns: page.wide ? 3 : 2
            spacing: 8
            Repeater {
                model: page.defaults
                Interactive {
                    id: da
                    required property var modelData
                    required property int index
                    readonly property var e: page.entry(modelData.id)
                    width: (defs.width - defs.spacing * (defs.columns - 1)) / defs.columns
                    height: 96
                    restRadius: Md.cornerL; pressedRadius: Md.cornerM
                    color: Md.surfaceContainer
                    onClicked: page.Window.window.snack("Würde alle passenden Apps zur Wahl zeigen")
                    Column {
                        x: 16; y: 14
                        Row { spacing: 6
                            Icon { name: da.modelData.sym; size: 16; color: Md.primary; anchors.verticalCenter: parent.verticalCenter }
                            Txt { role: "labelMedium"; text: da.modelData.role; color: Md.primary; anchors.verticalCenter: parent.verticalCenter } }
                    }
                    Image { x: 16; y: 44; width: 36; height: 36; sourceSize: Qt.size(72, 72); source: page.iconOf(da.modelData.id) }
                    Txt { x: 62; y: 52; width: parent.width - 62 - 40; role: "titleMedium"; text: da.e ? da.e.name : da.modelData.id; elide: Text.ElideRight }
                    Icon { anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } name: "unfold_more"; color: Md.surfaceVariantInk }
                }
            }
        }

        // ---- start menu ----
        Column {
            visible: page.tab === "menu"
            width: parent.width
            spacing: 8
            Txt { x: 16; width: parent.width - 32; wrapMode: Text.WordWrap; role: "bodyMedium"; color: Md.surfaceVariantInk
                text: "Was im Startmenü steht. Augen-Symbol blendet aus, ein Klick ändert Name und Symbol." }
            Column {
                width: parent.width
                spacing: 2
                Repeater {
                    model: page.found.slice(0, 8)
                    Rectangle {
                        id: mr
                        required property var modelData
                        required property int index
                        readonly property bool off: page.hidden.includes(modelData.id)
                        width: parent.width; height: 56
                        topLeftRadius: index === 0 ? Md.cornerL : Md.cornerXS; topRightRadius: topLeftRadius
                        bottomLeftRadius: index === 7 ? Md.cornerL : Md.cornerXS; bottomRightRadius: bottomLeftRadius
                        color: Md.surfaceContainer
                        opacity: off ? 0.5 : 1
                        Image { x: 16; anchors.verticalCenter: parent.verticalCenter; width: 28; height: 28; sourceSize: Qt.size(56, 56)
                            source: mr.modelData.icon ? Quickshell.iconPath(mr.modelData.icon, true) : "" }
                        Txt { x: 60; anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; text: mr.modelData.name }
                        Row {
                            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                            IconButton { icon: "edit"; tip: "Umbenennen" }
                            IconButton { icon: mr.off ? "visibility_off" : "visibility"; tip: mr.off ? "Zeigen" : "Ausblenden"
                                onClicked: page.hidden = mr.off ? page.hidden.filter(x => x !== mr.modelData.id) : page.hidden.concat([mr.modelData.id]) }
                        }
                    }
                }
            }
            Button { variant: "tonal"; icon: "add"; text: "Eigener Eintrag (Befehl, Skript, Webseite)" }
        }

        // ---- autostart ----
        Column {
            visible: page.tab === "auto"
            width: parent.width
            spacing: 8
            Column {
                width: parent.width
                spacing: 2
                Repeater {
                    model: page.autostart
                    ListItem {
                        id: au
                        required property var modelData
                        required property int index
                        first: index === 0; last: index === page.autostart.length - 1
                        icon: "rocket_launch"; accent: index; lobes: [8, 5, 4, 9][index]
                        headline: modelData.name
                        supporting: modelData.bg ? "Startet im Hintergrund" : "Öffnet ein Fenster"
                        toggle: true; checked: modelData.on
                        onClicked: { const a = page.autostart.slice(); a[index] = Object.assign({}, modelData, { on: !modelData.on }); page.autostart = a }
                    }
                }
            }
            Button { variant: "tonal"; icon: "add"; text: "App hinzufügen" }
        }
    }
}
