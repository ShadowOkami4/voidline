import Quickshell
import QtQuick
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Month calendar with events, opened by clicking the clock, as the
// prototype draws it (PanelsMock): the month with its week, the days (today
// a shaped cookie, the chosen day ringed, a dot where something is
// planned), then the chosen day: what is planned, and from today what comes
// up next. Your own events can be added, changed (click them) and repeated.
PanelSurface {
    id: root

    open: Shell.panel === "calendar"
    anchor: Style.calendarAnchor
    panelWidth: 500
    panelHeight: column.implicitHeight + 56
    Behavior on panelHeight { Spring { duration: Motion.spatial; easing.bezierCurve: Motion.spatialCurve } }

    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property date today: clock.date
    // First day of the month on show.
    property date month: new Date(today.getFullYear(), today.getMonth(), 1)
    // The day whose events are listed.
    property date picked: today
    readonly property string pickedKey: Events.key(picked)
    readonly property var plans: Events.on(picked)
    // How often a new event comes back: "" | "weekly" | "monthly" | "yearly"
    property string repeat: ""

    onOpenChanged: if (open) {
        editing = ""
        month = new Date(today.getFullYear(), today.getMonth(), 1)
        picked = today
        repeat = ""
        what.text = ""
        when.text = ""
        adding = false
    }
    // The form for a new event is open.
    property bool adding: false

    // Turning the page: the grid slides out one way and in from the other.
    property real flip: 0
    function shift(by) { if (!turn.running) { turn.by = by; turn.start() } }
    function show(d) {
        const by = (d.getFullYear() - month.getFullYear()) * 12 + d.getMonth() - month.getMonth()
        if (by !== 0) { turn.by = by; turn.restart() }
    }
    function pick(d) { picked = d; show(d) }
    SequentialAnimation {
        id: turn
        property int by: 0
        readonly property int way: by > 0 ? 1 : -1
        NumberAnimation { target: root; property: "flip"; to: -turn.way; duration: Motion.effectsFast; easing.type: Easing.InCubic }
        ScriptAction { script: { root.month = new Date(root.month.getFullYear(), root.month.getMonth() + turn.by, 1); root.flip = turn.way } }
        NumberAnimation { target: root; property: "flip"; to: 0; duration: Motion.spatialFast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.spatialFastCurve }
    }

    // Id of the own event being changed, or "".
    property string editing: ""
    function editEvent(e) {
        adding = true
        editing = e.id
        what.text = e.title
        when.text = e.time || ""
        repeat = e.repeat || ""
        what.forceActiveFocus()
        what.selectAll()
    }
    function stopEditing() { editing = ""; what.text = ""; when.text = ""; repeat = ""; adding = false }
    onPickedKeyChanged: if (editing.length > 0) stopEditing()

    function addEvent() {
        if (what.text.trim().length === 0) return
        if (editing.length > 0) Events.update(editing, when.text, what.text, repeat)
        else Events.add(pickedKey, when.text, what.text, repeat)
        stopEditing()
    }

    // What is planned in the next two weeks after today: [{ date, e }].
    readonly property var upcoming: {
        void Events.all
        const out = []
        for (let i = 1; i < 15 && out.length < 5; ++i) {
            const d = new Date(today.getFullYear(), today.getMonth(), today.getDate() + i)
            for (const e of Events.on(d)) if (out.length < 6) out.push({ date: d, e: e, inDays: i })
        }
        return out
    }
    // ISO week number of a date.
    function week(d) {
        const t = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()))
        t.setUTCDate(t.getUTCDate() + 4 - (t.getUTCDay() || 7))
        return Math.ceil(((t - Date.UTC(t.getUTCFullYear(), 0, 1)) / 86400000 + 1) / 7)
    }

    readonly property int firstDay: Lang.locale.firstDayOfWeek      // 0 = Sunday
    // 42 cells, starting on the first weekday of the locale.
    readonly property int lead: (month.getDay() - firstDay + 7) % 7
    readonly property int length: new Date(month.getFullYear(), month.getMonth() + 1, 0).getDate()
    readonly property var days: {
        const lead = root.lead
        const out = []
        // only the weeks the month touches
        for (let i = 0; i < Math.ceil((lead + length) / 7) * 7; ++i) {
            const d = new Date(month.getFullYear(), month.getMonth(), 1 - lead + i)
            out.push({
                date: d,
                day: d.getDate(),
                inMonth: d.getMonth() === month.getMonth(),
                today: d.getFullYear() === today.getFullYear() && d.getMonth() === today.getMonth() && d.getDate() === today.getDate(),
                weekend: d.getDay() === 0 || d.getDay() === 6,
                busy: Events.busy(d)
            })
        }
        return out
    }


    Column {
        id: column
        x: 28; y: 28
        width: parent.width - 56
        spacing: 16

        // ---- the month ----
        Item {
            width: parent.width; height: 56
            opacity: root.shown(0)
            Column {
                anchors.verticalCenter: parent.verticalCenter
                M3.Txt { role: "headlineSmall"; text: Lang.date(root.month, "MMMM") }
                M3.Txt { role: "bodyMedium"; color: M3.Md.surfaceVariantInk
                    text: root.month.getFullYear() + " · " + Lang.t("Week %1", root.week(root.month.getMonth() === root.today.getMonth() && root.month.getFullYear() === root.today.getFullYear() ? root.today : root.month)) }
            }
            Row {
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                M3.IconButton {
                    visible: root.month.getMonth() !== root.today.getMonth() || root.month.getFullYear() !== root.today.getFullYear() || root.pickedKey !== Events.key(root.today)
                    icon: "today"; tip: Lang.t("Today")
                    onClicked: root.pick(root.today)
                }
                M3.IconButton { icon: "chevron_left"; tip: Lang.t("Previous month"); onClicked: root.shift(-1) }
                M3.IconButton { icon: "chevron_right"; tip: Lang.t("Next month"); onClicked: root.shift(1) }
            }
        }

        Grid {
            id: grid
            width: parent.width
            columns: 7
            readonly property real cell: width / 7
            opacity: 1 - Math.abs(root.flip)
            transform: Translate { x: root.flip * 44 }

            Repeater {
                model: 7
                M3.Txt {
                    required property int index
                    width: grid.cell; height: 36
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    role: "labelLarge"; color: M3.Md.surfaceVariantInk
                    text: Lang.locale.dayName((root.firstDay + index) % 7, Locale.ShortFormat).replace(/\.$/, "").slice(0, 2)
                    opacity: root.shown(1)
                }
            }
            Repeater {
                model: root.days
                Item {
                    id: cell
                    required property var modelData
                    required property int index
                    readonly property bool picked: Events.key(modelData.date) === root.pickedKey
                    readonly property real arrived: root.shown(1.5 + Math.floor(index / 7) * 0.4)
                    width: grid.cell; height: grid.cell - 6
                    // days of the next or last month keep their place but stay empty
                    opacity: modelData.inMonth ? arrived : 0
                    enabled: modelData.inMonth
                    transform: Translate { y: (1 - cell.arrived) * 14 }

                    Blob {
                        visible: cell.modelData.today
                        anchors.centerIn: parent
                        size: parent.height - 4; lobes: 9
                        fill: M3.Md.primary
                        rotation: root.shown(3) * 40
                        scale: press.pressed ? 0.88 : 1
                        Behavior on scale { NumberAnimation { duration: Motion.effectsFast } }
                    }
                    Rectangle {
                        visible: !cell.modelData.today
                        anchors.centerIn: parent
                        width: parent.height - 8; height: width; radius: width / 2
                        color: press.containsMouse ? M3.Md.alpha(M3.Md.surfaceInk, press.pressed ? 0.12 : 0.08) : "transparent"
                        border.width: cell.picked ? 2 : 0
                        border.color: M3.Md.primary
                        scale: press.pressed ? 0.88 : 1
                        Behavior on scale { NumberAnimation { duration: Motion.effectsFast } }
                    }
                    M3.Txt {
                        anchors.centerIn: parent
                        role: cell.modelData.today ? "titleMedium" : "bodyLarge"
                        text: String(cell.modelData.day)
                        color: cell.modelData.today ? M3.Md.primaryInk : cell.modelData.weekend ? M3.Md.surfaceVariantInk : M3.Md.surfaceInk
                    }
                    // something is planned
                    Rectangle {
                        visible: cell.modelData.busy && !cell.modelData.today
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom; anchors.bottomMargin: 2
                        width: 6; height: 6; radius: 3
                        color: M3.Md.tertiary
                    }
                    MouseArea {
                        id: press
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.pick(cell.modelData.date)
                    }
                }
            }
        }

        Rectangle { width: parent.width; height: 1; color: M3.Md.outlineVariant; opacity: root.shown(3) }

        // ---- the chosen day ----
        Column {
            width: parent.width
            spacing: 2
            opacity: root.shown(3.5)
            M3.Txt { role: "titleMedium"; text: Lang.date(root.picked, Lang.t("dddd, d MMMM")) }
            M3.Txt { role: "bodyMedium"; color: M3.Md.surfaceVariantInk
                text: root.plans.length === 0 ? Lang.t("Nothing planned") : root.plans.length === 1 ? Lang.t("1 event") : Lang.t("%1 events", root.plans.length) }
        }

        // its events, then (from today) what comes up
        Column {
            id: agenda
            width: parent.width
            spacing: 4
            opacity: root.shown(4)
            readonly property bool fromToday: root.pickedKey === Events.key(root.today)
            readonly property var items: root.plans.map(e => ({ e: e, label: e.time || Lang.t("All day") }))
                .concat(fromToday ? root.upcoming.map(u => ({ e: u.e, label: Lang.date(u.date, Lang.t("ddd d.")) })) : [])
            Repeater {
                model: agenda.items
                M3.Interactive {
                    id: plan
                    required property var modelData
                    required property int index
                    readonly property bool own: !!modelData.e.own
                    readonly property bool changing: root.editing === modelData.e.id
                    width: agenda.width; height: 56
                    topLeftRadius: index === 0 ? M3.Md.cornerL : 4; topRightRadius: topLeftRadius
                    bottomLeftRadius: index === agenda.items.length - 1 ? M3.Md.cornerL : 4; bottomRightRadius: bottomLeftRadius
                    restRadius: 4
                    color: changing ? M3.Md.secondaryContainer : M3.Md.surfaceContainerHigh
                    interactive: own
                    onClicked: changing ? root.stopEditing() : root.editEvent(modelData.e)
                    // Each one slides in when the day changes.
                    NumberAnimation on opacity { from: 0; to: 1; duration: Motion.effectsSlow }
                    Rectangle { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 4; height: 28; radius: 2
                        color: plan.own ? M3.Md.primary : M3.Md.tertiary }
                    M3.Txt { id: lab; x: 30; anchors.verticalCenter: parent.verticalCenter; width: 70; elide: Text.ElideRight
                        role: "labelLarge"; color: M3.Md.surfaceVariantInk; text: plan.modelData.label }
                    Column {
                        x: 104; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - x - (gone.visible ? 52 : 16)
                        M3.Txt { width: parent.width; elide: Text.ElideRight; role: "bodyLarge"; text: plan.modelData.e.title
                            color: plan.changing ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk }
                        M3.Txt {
                            visible: !!plan.modelData.e.repeat
                            role: "bodySmall"; color: M3.Md.surfaceVariantInk
                            text: plan.modelData.e.repeat === "daily" ? Lang.t("Daily") : plan.modelData.e.repeat === "weekly" ? Lang.t("Weekly")
                                : plan.modelData.e.repeat === "monthly" ? Lang.t("Monthly") : plan.modelData.e.repeat === "yearly" ? Lang.t("Yearly") : ""
                        }
                    }
                    M3.IconButton {
                        id: gone
                        visible: plan.own && (plan.hovered || plan.changing)
                        anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter
                        icon: "close"; tip: Lang.t("Remove")
                        onClicked: { if (plan.changing) root.stopEditing(); Events.remove(plan.modelData.e.id) }
                    }
                }
            }
        }

        // ---- a new event, or changing one ----
        M3.Button {
            visible: !root.adding
            variant: "tonal"; icon: "add"
            text: Lang.t("Add event")
            opacity: root.shown(4.5)
            onClicked: { root.adding = true; what.forceActiveFocus() }
        }
        Column {
            visible: root.adding
            width: parent.width
            spacing: 10
            Rectangle {
                width: parent.width; height: 56; radius: 16
                color: "transparent"
                border.width: what.activeFocus ? 2 : 1
                border.color: what.activeFocus ? M3.Md.primary : M3.Md.outline
                Rectangle { x: 14; y: -10; width: wl.implicitWidth + 10; height: 20; color: M3.Md.surfaceContainer
                    M3.Txt { id: wl; anchors.centerIn: parent; role: "labelMedium"; color: what.activeFocus ? M3.Md.primary : M3.Md.surfaceVariantInk
                        text: root.editing.length > 0 ? Lang.t("Change the event") : Lang.t("New event on %1", Lang.date(root.picked, Lang.t("d MMMM"))) } }
                TextInput {
                    id: what
                    anchors.fill: parent; anchors.leftMargin: 18; anchors.rightMargin: 18
                    verticalAlignment: TextInput.AlignVCenter
                    maximumLength: 80
                    color: M3.Md.surfaceInk
                    selectionColor: M3.Md.primaryContainer
                    font.family: M3.Md.font
                    font.features: ({ "liga": 0, "clig": 0 })
                    font.pixelSize: 16
                    clip: true
                    Keys.onReturnPressed: root.addEvent()
                    Keys.onEnterPressed: root.addEvent()
                    Keys.onEscapePressed: root.stopEditing()
                    KeyNavigation.tab: when
                    M3.Txt {
                        visible: what.text.length === 0
                        anchors.verticalCenter: parent.verticalCenter
                        role: "bodyLarge"; color: M3.Md.surfaceVariantInk
                        text: Lang.t("What is it called?")
                    }
                }
            }
            Row {
                width: parent.width
                spacing: 8
                Rectangle {
                    width: 140; height: 48; radius: 24
                    color: M3.Md.surfaceContainerHighest
                    border.width: when.activeFocus ? 2 : (when.text.length > 0 && Events.tidyTime(when.text) === "" ? 2 : 0)
                    border.color: when.text.length > 0 && Events.tidyTime(when.text) === "" ? M3.Md.error : M3.Md.primary
                    M3.Icon { id: watch; x: 14; anchors.verticalCenter: parent.verticalCenter; name: "schedule"; size: 20; color: M3.Md.surfaceVariantInk }
                    TextInput {
                        id: when
                        anchors.left: watch.right; anchors.leftMargin: 8
                        anchors.right: parent.right; anchors.rightMargin: 12
                        height: parent.height
                        verticalAlignment: TextInput.AlignVCenter
                        maximumLength: 5
                        color: M3.Md.surfaceInk
                        selectionColor: M3.Md.primaryContainer
                        font.family: M3.Md.font
                        font.features: ({ "liga": 0, "clig": 0 })
                        font.pixelSize: 15
                        clip: true
                        Keys.onReturnPressed: root.addEvent()
                        Keys.onEnterPressed: root.addEvent()
                        Keys.onEscapePressed: root.stopEditing()
                        KeyNavigation.tab: what
                        M3.Txt { visible: when.text.length === 0; anchors.verticalCenter: parent.verticalCenter
                            role: "labelLarge"; color: M3.Md.surfaceVariantInk; text: Lang.t("All day") }
                    }
                }
                // once, weekly, monthly, yearly
                M3.Interactive {
                    width: parent.width - 140 - 8 - 8 - cancel.width - 8 - save.width
                    height: 48
                    restRadius: root.repeat.length > 0 ? 16 : 24; pressedRadius: 12
                    color: root.repeat.length > 0 ? M3.Md.secondaryContainer : M3.Md.surfaceContainerHighest
                    ink: root.repeat.length > 0 ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk
                    onClicked: root.repeat = root.repeat === "" || root.repeat === "daily" ? "weekly" : (root.repeat === "weekly" ? "monthly" : (root.repeat === "monthly" ? "yearly" : ""))
                    Row {
                        anchors.centerIn: parent
                        spacing: 6
                        M3.Icon { anchors.verticalCenter: parent.verticalCenter; name: root.repeat.length > 0 ? "repeat" : "looks_one"; size: 18
                            color: root.repeat.length > 0 ? M3.Md.secondaryContainerInk : M3.Md.surfaceVariantInk }
                        M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"
                            color: root.repeat.length > 0 ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk
                            text: root.repeat === "daily" ? Lang.t("Daily") : root.repeat === "weekly" ? Lang.t("Weekly") : (root.repeat === "monthly" ? Lang.t("Monthly") : (root.repeat === "yearly" ? Lang.t("Yearly") : Lang.t("Once"))) }
                    }
                }
                M3.IconButton { id: cancel; anchors.verticalCenter: parent.verticalCenter; icon: "close"; tip: Lang.t("Cancel"); onClicked: root.stopEditing() }
                M3.IconButton { id: save; anchors.verticalCenter: parent.verticalCenter; icon: "check"; variant: "filled"; tip: Lang.t("Save")
                    enabled: what.text.trim().length > 0; onClicked: root.addEvent() }
            }
        }
    }
}
