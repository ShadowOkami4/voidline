import QtQuick
import QtTest
import QtQuick.Controls as QQC
import "../shell/compositor/Tasks.js" as Tasks

TestCase {
    name: "Desktop"
    when: windowShown
    width: 500; height: 500
    visible: true
    Component {
        id: cell
        MouseArea {
            width: 110; height: 112
            hoverEnabled: true
            onWheel: event => event.accepted = false
        }
    }
    GridView {
        id: apps
        y: 310; width: 220; height: 150; clip: true
        cellWidth: 110; cellHeight: 112
        model: 100; delegate: cell
        boundsBehavior: Flickable.StopAtBounds
        SettingsWheel { id: appsWheel; view: apps }
    }
    ListView {
        id: rows
        x: 240; y: 310; width: 220; height: 150; clip: true
        model: 100; delegate: cell
        boundsBehavior: Flickable.StopAtBounds
        SettingsWheel { view: rows }
    }
    function test_panelViews() {
        verify(appsWheel.fullyVisible(apps.itemAtIndex(0)))
        verify(!appsWheel.fullyVisible(apps.itemAtIndex(2)))
        for (const panel of [apps, rows]) {
            panel.positionViewAtBeginning()
            mouseWheel(panel, 60, 75, 0, -120)
            compare(panel.contentY - panel.originY, wheel.step)
            for (let i=0; i<5; i++) mouseWheel(panel, 60, 75, 0, -120)
            mouseWheel(panel, 60, 75, 0, 15)
            wait(250)
            compare(panel.contentY - panel.originY, wheel.step * (6 - 1/8))
        }
    }
    function test_windows() {
        const a = {id: 1, focused: true, minimized: true, mapped: false}
        const b = {id: 2, appId: "steamwebhelper", hidden: false, mapped: false}
        const c = {id: 3, appId: "steamwebhelper", mapped: true, title: "", handle: null}
        const d = {id: 4, workspace: 99}
        const wins = Tasks.usable([a,a,b,c,d])
        compare(wins.map(w => w.id), [1,3,4])
        compare(Tasks.reconcile([c,c,b,a],wins).map(w => w.id), [3,1,4])
        compare(Tasks.reconcile(wins,[]), [])
    }
    function test_clientLifecycle() {
        const a = {id:"aa", mapped:true, title:"", handle:null, workspace:12}
        const b = {id:"bb", mapped:true, hidden:false, appId:"Steamwebhelper"}
        const c = {id:"cc", minimized:true, focused:true, mapped:false}
        const stale = {id:"dd", mapped:true}
        const raw = [a,b,c,stale,a,{id:"ee"}]
        const clients = [{address:"0xAA", mapped:true}, {address:"0xbb", mapped:false},
                         {address:"0xcc", mapped:false}]
        let flags = Tasks.snapshot(clients)
        const first = Tasks.usable(raw,flags)
        compare(first.map(w=>w.id), ["aa","cc"])
        compare(Tasks.opening(first).map(w=>w.id), ["aa","cc"])
        clients[1].mapped = true
        flags = Tasks.snapshot(clients)
        const next = Tasks.reconcile(first, Tasks.usable(raw,flags))
        compare(next.map(w=>w.id), ["aa","cc","bb"])
        compare(Tasks.selection(next.slice(1), "bb", 2), 1)
        compare(Tasks.selection(next.slice(1), "aa", 0), 0)
        compare(Tasks.selection([], "bb", 1), 0)
        compare(Tasks.usable(raw, Tasks.snapshot([])), [])
        compare(Tasks.usable([{id:"ab"}], null), [])
        compare(Tasks.usable([a,c], null).length, 2)
        compare(Tasks.usable([{id:1,title:"",handle:null,workspace:99}]).length, 1)
        {
            let rejected = false
            try { Tasks.snapshot([{address:"0xaa"}]) } catch (_) { rejected = true }
            verify(rejected)
        }
    }
    function test_ambiguousPreview() {
        const a = {id:1,app_id:"app",title:""}
        const b = {id:2,app_id:"app",title:""}
        const h = {appId:"app",title:""}
        compare(Tasks.preview(a,[a],[h]), h)
        compare(Tasks.preview(a,[a,b],[h]), null)
        compare(Tasks.preview(a,[a],[h,h]), null)
    }
    Flickable {
        id: pane
        width: 360; height: 300
        contentHeight: 4000
        boundsBehavior: Flickable.StopAtBounds
        SettingsWheel { id: wheel; view: pane }
        Keys.onPressed: event => wheel.pageKey(event)
        QQC.ScrollBar.vertical: SettingsScrollBar { id: bar }
        Flickable {
            id: nested
            y: 145; width: 140; height: 130; contentHeight: 950
            boundsBehavior: Flickable.StopAtBounds
            SettingsWheel { view: nested }
            MouseArea { width: 140; height: 950; onWheel: e => e.accepted = false }
        }
        ListView {
            id: strip
            flickableDirection: Flickable.HorizontalFlick
            width: 330; height: 140; clip: true
            orientation: ListView.Horizontal
            model: 12
            delegate: Item { width: 188; height: 120 }
            QQC.ScrollBar.horizontal: SettingsScrollBar { id: hbar }
            boundsBehavior: Flickable.StopAtBounds
            SettingsWheel { view: strip; itemWidth: 188; horizontal: true }
        }
    }
    function init() {
        strip.currentIndex = 0
        pane.contentY = 0
        strip.contentX = 0
        nested.contentY = 0
        wait(30)
    }
    function test_wheel() {
        const step = Qt.styleHints.wheelScrollLines * Math.ceil(wheel.metrics.lineSpacing)
        mouseWheel(pane, 200, 200, 0, -120)
        compare(pane.contentY, step)
        for (let i=0;i<5;i++) mouseWheel(pane, 200, 200, 0, -120)
        compare(pane.contentY, step*6)
        wait(200)
        compare(pane.contentY, step*6)
        mouseWheel(pane, 200, 200, 0, 15)
        compare(pane.contentY, step*(6-1/8))
    }
    function test_highResolutionWheel() {
        for (let i=0; i<8; i++) mouseWheel(pane, 200, 200, 0, -15)
        compare(pane.contentY, wheel.step)
        for (let i=0; i<8; i++) mouseWheel(pane, 200, 200, 0, 15)
        compare(pane.contentY, 0)
    }
    function test_nested() {
        mouseWheel(pane, 60, 200, 0, -120)
        wait(200)
        compare(nested.contentY, wheel.step)
        compare(pane.contentY, 0)
        mouseWheel(pane, 60, 30, 0, -120, Qt.NoButton, Qt.ShiftModifier)
        compare(strip.contentX, 188)
        mouseWheel(pane, 60, 30, -120, 0)
        compare(strip.contentX, 376)
        mouseWheel(pane, 60, 30, -120, -30)
        wait(200)
        compare(strip.contentX, 564)
        compare(pane.contentY, 0)
        mouseWheel(pane, 60, 30, 0, -120)
        wait(250)
        compare(pane.contentY, wheel.step)
        compare(strip.contentX, 564)
    }
    function test_horizontalDrag() {
        verify(hbar.visible && hbar.interactive && hbar.height >= 10)
        mouseDrag(hbar, 10, hbar.height/2, 90, 0)
        verify(strip.contentX > 0)
        compare(pane.contentY, 0)
    }
    function test_keyboard() {
        pane.forceActiveFocus()
        keyClick(Qt.Key_PageDown)
        compare(pane.contentY, pane.height)
        keyClick(Qt.Key_PageUp)
        compare(pane.contentY, 0)
        strip.forceActiveFocus()
        keyClick(Qt.Key_Right)
        compare(strip.currentIndex, 1)
        keyClick(Qt.Key_Left)
        compare(strip.currentIndex, 0)
    }
    function test_drag() {
        verify(bar.visible && bar.interactive && bar.width >= 10)
        mouseDrag(bar, bar.width/2, 10, 0, 90)
        verify(pane.contentY > 0)
        pane.contentHeight = 200
        tryCompare(bar, "visible", false)
        pane.contentHeight = 4000
    }
}
