import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// The start menu: rename apps, give them another icon or command, hide them,
// or add entries of your own. A change is saved the way every launcher and
// app menu understands: as your own copy of the app's entry in
// ~/.local/share/applications, which wins over the one the app installed and
// is not touched by updates. Voidline marks its copies, so "Undo changes"
// only ever removes what it made.
ColumnLayout {
    id: page
    spacing: 24

    readonly property string localDir: (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share") + "/applications"

    // { id: "copy" | "own" } for entries Voidline wrote: "copy" changes an
    // installed app, "own" was added here.
    property var edited: ({})
    property string query: ""
    // Inside the Apps page, its hero holds the search.
    property bool embedded: false
    property bool showAll: false
    property string open: ""        // id of the entry being edited, "+" for a new one
    property string busy: ""

    // Every app the menu can show, plus the ones hidden here.
    readonly property var apps: DesktopEntries.applications.values
        .filter(e => !e.noDisplay || page.edited[e.id] !== undefined)
        .sort((a, b) => a.name.localeCompare(b.name))
    readonly property var matches: {
        const q = query.trim().toLowerCase()
        if (q.length === 0) return apps
        return apps.filter(e => e.name.toLowerCase().includes(q) || e.id.toLowerCase().includes(q)
            || (e.genericName || "").toLowerCase().includes(q) || (e.execString || "").toLowerCase().includes(q))
    }
    readonly property var visibleApps: showAll || query.length > 0 ? matches : matches.slice(0, 40)
    readonly property int hiddenCount: apps.filter(e => e.noDisplay).length
    readonly property int editedCount: Object.keys(edited).length

    function entry(id) { return DesktopEntries.applications.values.find(e => e.id === id) ?? null }
    function clean(s) { return String(s ?? "").replace(/[\r\n]+/g, " ").trim() }

    // ---- the entry being edited ---------------------------------------------------
    property string dName: ""
    property string dComment: ""
    property string dExec: ""
    property string dIcon: ""
    property bool dTerminal: false
    function edit(e) {
        if (!e) { open = ""; return }
        if (open === e.id) { open = ""; return }
        dName = e.name
        dComment = e.comment || ""
        dExec = e.execString || ""
        dIcon = e.icon || ""
        dTerminal = e.runInTerminal
        open = e.id
    }
    function startNew() {
        dName = ""; dComment = ""; dExec = ""; dIcon = ""; dTerminal = false
        open = open === "+" ? "" : "+"
    }
    readonly property bool draftOk: clean(dName).length > 0 && clean(dExec).length > 0

    function save() {
        if (!draftOk || busy.length > 0) return
        let id = open
        const sets = ["Name=" + clean(dName), "Comment=" + clean(dComment), "Exec=" + clean(dExec),
            "Icon=" + clean(dIcon), "Terminal=" + (dTerminal ? "true" : "false")]
        if (id === "+") {
            const slug = clean(dName).toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "") || "app"
            id = "voidline-" + slug
            let n = 2
            while (entry(id) || edited[id] !== undefined) id = "voidline-" + slug + "-" + n++
            sets.push("Type=Application", "X-Voidline-Created=true")
        }
        run("set", id, sets)
        open = id
    }
    function setHidden(e, hide) { run("set", e.id, ["NoDisplay=" + (hide ? "true" : "")]) }
    function undo(id) { run("undo", id, []); if (open === id) open = "" }

    function run(op, id, sets) {
        // Steam names its shortcuts after the game, spaces and all.
        if (!/^[\w .@+()-]+$/.test(id) || id.trim() !== id) return
        busy = id
        writer.command = ["sh", "-c", writeScript, "sh", op, id, sets.join("\n")]
        writer.running = true
    }

    // Finds the installed entry, copies it once, and sets only the keys
    // given; a key given empty is removed. A new name or description also
    // removes the translations of the old one, or those would still show.
    readonly property string writeScript: `
op=$1 id=$2
loc="\${XDG_DATA_HOME:-$HOME/.local/share}/applications"
mkdir -p "$loc"
own="$loc/$id.desktop"
orig=""
IFS=:
for d in \${XDG_DATA_DIRS:-/usr/local/share:/usr/share}; do
    [ -f "$d/applications/$id.desktop" ] && [ "$d/applications/$id.desktop" != "$own" ] && { orig="$d/applications/$id.desktop"; break; }
done
unset IFS
# Entries that exist only in your own folder (Steam's shortcuts, apps
# installed for you alone) are kept as they were before the first change,
# so "Undo changes" can put them back instead of deleting them.
kept="\${XDG_DATA_HOME:-$HOME/.local/share}/voidline/menu-backup"
if [ "$op" = undo ]; then
    if [ -f "$kept/$id.desktop" ]; then mv -f "$kept/$id.desktop" "$own"
    elif grep -q '^X-Voidline-Edited=true' "$own" 2>/dev/null && { [ -n "$orig" ] || grep -q '^X-Voidline-Created=true' "$own"; }; then rm -f "$own"
    fi
else
    if [ -f "$own" ] && ! grep -q '^X-Voidline-Edited=true' "$own" && [ ! -f "$kept/$id.desktop" ]; then
        mkdir -p "$kept" && cp "$own" "$kept/$id.desktop"
    fi
    if [ ! -f "$own" ]; then
        if [ -n "$orig" ]; then cp "$orig" "$own"; else printf '[Desktop Entry]\\nType=Application\\nCategories=Utility;\\n' > "$own"; fi
    fi
    SETS="$3" awk '
BEGIN { n = split(ENVIRON["SETS"], kv, "\\n")
        for (i = 1; i <= n; i++) { p = index(kv[i], "="); if (p < 2) continue; k = substr(kv[i], 1, p - 1); val[k] = substr(kv[i], p + 1); keys[++m] = k } }
function flush() { if (!done) { for (i = 1; i <= m; i++) if (val[keys[i]] != "") print keys[i] "=" val[keys[i]]; print "X-Voidline-Edited=true"; done = 1 } }
/^\\[/ { if (insec) flush(); insec = ($0 == "[Desktop Entry]"); print; next }
insec { p = index($0, "="); if (p > 1) { key = substr($0, 1, p - 1); base = key; sub(/\\[.*$/, "", base); gsub(/ +$/, "", base)
        if ((base in val) || base == "X-Voidline-Edited") next } }
{ print }
END { if (insec) flush() }' "$own" > "$own.new" && mv "$own.new" "$own"
fi
command -v update-desktop-database >/dev/null && update-desktop-database -q "$loc" 2>/dev/null
exit 0`

    Process {
        id: writer
        onExited: { page.busy = ""; scan.running = true }
    }

    // Which entries Voidline wrote.
    Process {
        id: scan
        running: true
        command: ["sh", "-c", `
loc="\${XDG_DATA_HOME:-$HOME/.local/share}/applications"
for f in "$loc"/*.desktop; do
    grep -q '^X-Voidline-Edited=true' "$f" 2>/dev/null || continue
    id=\${f##*/}; id=\${id%.desktop}; kind=kept
    grep -q '^X-Voidline-Created=true' "$f" && kind=own
    IFS=:
    for d in \${XDG_DATA_DIRS:-/usr/local/share:/usr/share}; do [ -f "$d/applications/$id.desktop" ] && [ "$d/applications/$id.desktop" != "$f" ] && kind=copy; done
    unset IFS
    [ -f "\${XDG_DATA_HOME:-$HOME/.local/share}/voidline/menu-backup/$id.desktop" ] && kind=local
    echo "$id|$kind"
done
exit 0`]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = {}
                for (const line of text.split("\n")) {
                    const p = line.split("|")
                    if (p.length === 2 && p[0].length > 0) out[p[0]] = p[1]
                }
                page.edited = out
            }
        }
    }

    // A picture of your own as the icon: copied next to Voidline's data, so
    // it stays when the original is moved.
    Process {
        id: pickIcon
        property string target: ""
        command: ["sh", "-c", `
f=$(zenity --file-selection --title="$2" --file-filter="*.png *.svg *.jpg *.jpeg *.webp *.ico" 2>/dev/null) || exit 0
[ -f "$f" ] || exit 0
dir="\${XDG_DATA_HOME:-$HOME/.local/share}/voidline/app-icons"
mkdir -p "$dir"
ext=\${f##*.}
out="$dir/$1-$(date +%s).$ext"
cp "$f" "$out" && echo "$out"`, "sh", target, Lang.t("Choose an icon")]
        stdout: StdioCollector {
            onStreamFinished: { const p = text.trim(); if (p.startsWith("/")) page.dIcon = p }
        }
    }

    // ---- pieces ------------------------------------------------------------------
    component Field: ColumnLayout {
        id: field
        property string label: ""
        property string value: ""
        property string hint: ""
        property bool mono: false
        signal changed(string text)
        Layout.fillWidth: true
        spacing: 6
        Label { text: field.label; font.pixelSize: Theme.textLabel + 1; font.weight: Font.DemiBold; color: M3.Md.surfaceVariantInk }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 46
            radius: input.activeFocus ? Theme.cornerM : height / 2
            color: M3.Md.surfaceContainerHigh
            border.width: input.activeFocus ? 2 : 0
            border.color: M3.Md.primary
            Behavior on radius { Spring {} }
            TextInput {
                id: input
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                anchors.verticalCenter: parent.verticalCenter
                text: field.value
                color: M3.Md.surfaceInk
                selectionColor: M3.Md.primaryContainer
                selectByMouse: true
                font.family: field.mono ? "monospace" : Theme.font
                font.features: ({ "liga": 0, "clig": 0 })
                font.pixelSize: Theme.textBody
                clip: true
                onTextEdited: field.changed(text)
                Label {
                    visible: input.text.length === 0 && !input.activeFocus
                    anchors.verticalCenter: parent.verticalCenter
                    text: field.hint
                    color: M3.Md.surfaceVariantInk
                    opacity: 0.7
                }
            }
        }
    }

    component Action: Pressable {
        id: act
        property string text: ""
        property bool primary: false
        property bool danger: false
        implicitWidth: Math.max(110, actLabel.implicitWidth + 40)
        implicitHeight: 44
        color: danger ? M3.Md.errorContainer : (primary ? M3.Md.primary : M3.Md.secondaryContainer)
        tint: danger ? M3.Md.errorContainerInk : (primary ? M3.Md.primaryInk : M3.Md.secondaryContainerInk)
        opacity: enabledInput ? 1 : 0.45
        Label {
            id: actLabel
            anchors.centerIn: parent
            text: act.text
            font.weight: Font.Bold
            color: act.tint
        }
    }

    // The editor, under the entry it changes (or under "New entry").
    component Editor: ColumnLayout {
        id: ed
        property string entryId: ""
        readonly property string kind: page.edited[entryId] ?? ""
        Layout.fillWidth: true
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            spacing: 16
            // What it will look like in the menu.
            Rectangle {
                implicitWidth: 92
                implicitHeight: 104
                radius: Theme.cornerL
                color: M3.Md.surfaceContainerHigh
                AppIcon { anchors.horizontalCenter: parent.horizontalCenter; y: 14; size: 48; icon: page.clean(page.dIcon); name: page.dName }
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 72
                    width: parent.width - 12
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: page.dName || "…"
                    font.pixelSize: Theme.textLabel
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12
                Field { label: Lang.t("Name"); value: page.dName; hint: Lang.t("What the menu shows"); onChanged: t => page.dName = t }
                Field { label: Lang.t("Description"); value: page.dComment; hint: Lang.t("Shown under the name, optional"); onChanged: t => page.dComment = t }
            }
        }
        Field {
            label: Lang.t("Command")
            value: page.dExec
            mono: true
            hint: Lang.t("e.g. firefox --private-window %u")
            onChanged: t => page.dExec = t
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Field { label: Lang.t("Icon"); value: page.dIcon; hint: Lang.t("Icon name or picture"); onChanged: t => page.dIcon = t }
            Action {
                Layout.alignment: Qt.AlignBottom
                text: Lang.t("Picture…")
                enabledInput: !pickIcon.running
                onClicked: { pickIcon.target = ed.entryId === "+" ? "new" : ed.entryId; pickIcon.running = true }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            Label { Layout.fillWidth: true; text: Lang.t("Run in a terminal"); color: M3.Md.surfaceInk }
            Toggle { checked: page.dTerminal; onToggled: v => page.dTerminal = v }
        }
        Flow {
            Layout.fillWidth: true
            spacing: 10
            Action {
                primary: true
                text: page.busy.length > 0 ? Lang.t("Saving…") : (ed.entryId === "+" ? Lang.t("Add to menu") : Lang.t("Save"))
                enabledInput: page.draftOk && page.busy.length === 0
                onClicked: page.save()
            }
            Action {
                visible: ed.kind === "copy" || ed.kind === "local"
                text: Lang.t("Undo changes")
                onClicked: page.undo(ed.entryId)
            }
            Action {
                visible: ed.kind === "own"
                danger: true
                text: Lang.t("Remove")
                onClicked: page.undo(ed.entryId)
            }
            Action {
                text: Lang.t("Close")
                onClicked: page.open = ""
            }
        }
    }

    // ---- page --------------------------------------------------------------------
    SegGroup {
        title: Lang.t("Your menu")
        SegItem {
            icon: "list_alt"
            hue: 1
            lobes: 8
            title: Lang.t("%1 apps in the menu").arg(page.apps.length - page.hiddenCount)
            description: Lang.t("Rename apps, give them another icon or command, or hide them. Changes are saved as your own copy of the entry, so every launcher sees them and app updates do not undo them.")
                + (page.editedCount > 0 ? " " + Lang.t("%1 changed, %2 hidden.").arg(page.editedCount).arg(page.hiddenCount) : "")
        }
        SegItem {
            id: newItem
            readonly property bool expanded: page.open === "+"
            icon: "add"
            hue: 3
            lobes: 5
            title: Lang.t("New entry")
            description: Lang.t("A command, script or website of your own in the menu.")
            clickable: true
            onClicked: page.startNew()
            MIcon { icon: newItem.expanded ? "expand_less" : "expand_more"; size: 24; color: M3.Md.surfaceVariantInk }
            extra: Loader {
                Layout.fillWidth: true
                active: page.open === "+"
                visible: active
                sourceComponent: Editor { entryId: "+" }
            }
        }
    }

    // Search
    Rectangle {
        visible: !page.embedded
        Layout.fillWidth: true
        implicitHeight: 52
        radius: height / 2
        color: M3.Md.surfaceContainer
        border.width: search.activeFocus ? 2 : 0
        border.color: M3.Md.primary
        MIcon { id: lens; x: 20; anchors.verticalCenter: parent.verticalCenter; icon: "search"; size: 22; color: M3.Md.surfaceVariantInk }
        TextInput {
            id: search
            anchors.left: lens.right
            anchors.leftMargin: 12
            anchors.right: parent.right
            anchors.rightMargin: 20
            anchors.verticalCenter: parent.verticalCenter
            color: M3.Md.surfaceInk
            selectionColor: M3.Md.primaryContainer
            font.family: Theme.font
            font.features: ({ "liga": 0, "clig": 0 })
            font.pixelSize: Theme.textBody
            clip: true
            onTextChanged: page.query = text
            Label {
                visible: search.text.length === 0
                anchors.verticalCenter: parent.verticalCenter
                text: Lang.t("Find an app")
                color: M3.Md.surfaceVariantInk
            }
        }
    }

    SegGroup {
        title: page.query.length > 0 ? Lang.t("%1 found").arg(page.matches.length) : Lang.t("Apps")
        Repeater {
            model: page.visibleApps
            SegItem {
                id: row
                required property var modelData
                readonly property bool expanded: page.open === modelData.id
                readonly property string kind: page.edited[modelData.id] ?? ""
                appIcon: modelData.icon || ""
                appName: modelData.name
                dimmed: modelData.noDisplay
                title: modelData.name
                description: [
                    modelData.noDisplay ? Lang.t("Hidden") : "",
                    (kind === "copy" || kind === "local" || kind === "kept") ? Lang.t("Changed") : (kind === "own" ? Lang.t("Added by you") : ""),
                    modelData.comment || modelData.genericName || ""
                ].filter(s => s.length > 0).join(" · ")
                clickable: true
                onClicked: page.edit(modelData)
                Row {
                    spacing: 14
                    Toggle {
                        anchors.verticalCenter: parent.verticalCenter
                        checked: !row.modelData.noDisplay
                        onToggled: v => page.setHidden(row.modelData, !v)
                    }
                    MIcon { anchors.verticalCenter: parent.verticalCenter; icon: row.expanded ? "expand_less" : "expand_more"; size: 24; color: M3.Md.surfaceVariantInk }
                }
                extra: Loader {
                    Layout.fillWidth: true
                    active: row.expanded
                    visible: active
                    sourceComponent: Editor { entryId: row.modelData.id }
                }
            }
        }
        SegItem {
            visible: !page.showAll && page.query.length === 0 && page.matches.length > page.visibleApps.length
            icon: "expand_more"
            hue: 2
            title: Lang.t("Show all %1 apps").arg(page.matches.length)
            clickable: true
            onClicked: page.showAll = true
        }
    }
}
