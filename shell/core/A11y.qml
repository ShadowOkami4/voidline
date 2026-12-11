pragma Singleton

import Quickshell
import QtQuick

// What a screen reader (Orca) is told about the shell's controls. Buttons,
// switches and sliders describe themselves through Qt's Accessible
// properties; this works out the words when a control has no label of its
// own: the text inside it, else its symbol's name, else the title of the row
// it sits in.
Singleton {
    id: root

    // The words shown inside an item: its visible texts, in order.
    function textIn(item) {
        const words = []
        collect(item, words, 0)
        return words.join(", ")
    }
    function collect(item, words, depth) {
        if (!item || depth > 8) return
        for (const c of item.children) {
            if (!c.visible) continue
            // A symbol (MIcon) is a ligature name, not words; it is used only
            // when nothing else is there (see iconIn).
            if (c.icon === undefined && typeof c.text === "string" && c.font !== undefined) {
                const t = c.text.trim()
                if (t.length > 0 && !words.includes(t)) words.push(t)
            } else {
                collect(c, words, depth + 1)
            }
        }
    }
    // Words for the symbols that stand alone on buttons; others are read as
    // their name ("delete_sweep" → "delete sweep").
    readonly property var iconWords: ({
        add: "Add", remove: "Remove", delete: "Delete", delete_sweep: "Delete all", clear_all: "Clear all",
        close: "Close", check: "Done", edit: "Rename", undo: "Undo", send: "Send", search: "Search",
        settings: "Settings", lock: "Lock", logout: "Log out", restart_alt: "Restart",
        power_settings_new: "Shut down", bedtime: "Sleep", keyboard: "On-screen keyboard", apps: "Apps",
        skip_previous: "Previous", skip_next: "Next", play_arrow: "Play", pause: "Pause",
        volume_up: "Mute", volume_off: "Unmute", mic: "Mute microphone", mic_off: "Unmute microphone",
        arrow_back: "Back", arrow_forward: "Forward", chevron_left: "Previous", chevron_right: "More",
        expand_less: "Show less", expand_more: "Show more", open_in_new: "Open", folder_open: "Open folder",
        eject: "Eject", today: "Today", star: "Favourite", palette: "Colours", key: "Password",
        grid_view: "All apps", blur_on: "Blur", add_link: "Add a link", add_location_alt: "Add a place",
        priority_high: "Important", refresh: "Refresh", more_vert: "More options", content_copy: "Copy",
        wifi: "Wi-Fi", bluetooth: "Bluetooth", dark_mode: "Dark mode", light_mode: "Light mode",
        notifications: "Notifications", notifications_off: "Do not disturb", screenshot_monitor: "Screenshot"
    })
    function wordsFor(icon) {
        const w = iconWords[icon]
        return w ? Lang.t(w) : icon.replace(/_/g, " ")
    }

    // The first symbol inside an item, as words.
    function iconIn(item, depth) {
        if (!item || (depth || 0) > 6) return ""
        for (const c of item.children) {
            if (!c.visible) continue
            if (typeof c.icon === "string" && c.icon.length > 0 && c.font !== undefined) return wordsFor(c.icon)
            const deeper = iconIn(c, (depth || 0) + 1)
            if (deeper.length > 0) return deeper
        }
        return ""
    }
    // The title of the settings row, tile or card a control sits in.
    function contextOf(item) {
        for (let p = item ? item.parent : null, n = 0; p && n < 12; p = p.parent, ++n) {
            if (typeof p.title === "string" && p.title.length > 0) return p.title
        }
        return ""
    }
    // Scrolls the list or page an item is in so the item can be seen; for
    // controls reached with Tab.
    function reveal(item) {
        for (let p = item ? item.parent : null; p; p = p.parent) {
            if (p.contentY === undefined || p.flickableDirection === undefined || !p.contentItem) continue
            const at = item.mapToItem(p.contentItem, 0, 0)
            const margin = 24
            if (at.y < p.contentY + margin) p.contentY = Math.max(0, at.y - margin)
            else if (at.y + item.height > p.contentY + p.height - margin)
                p.contentY = Math.min(Math.max(0, p.contentHeight - p.height), at.y + item.height - p.height + margin)
            return
        }
    }

    // A name for a control: its own label, the text in it, its symbol, the row.
    function nameOf(item, label) {
        if (label && label.length > 0) return label
        const t = textIn(item)
        if (t.length > 0) return t
        const icon = iconIn(item, 0)
        const ctx = contextOf(item)
        return icon.length > 0 && ctx.length > 0 ? icon + ", " + ctx : (icon || ctx)
    }
}
