import QtQuick
import QtTest
import "../shell/compositor/Tasks.js" as Tasks

TestCase {
    name: "Desktop"
    when: windowShown
    width: 500; height: 500
    visible: true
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
    Flickable {
        id: pane
        width: 360; height: 300
        contentHeight: 4000
        boundsBehavior: Flickable.StopAtBounds
        SettingsWheel { view: pane }
        Flickable {
            id: strip
            width: 330; height: 140; contentWidth: 1400
            boundsBehavior: Flickable.StopAtBounds
            SettingsWheel { view: strip; horizontal: true }
            SettingsWheel { view: strip; horizontal: true; orientation: Qt.Horizontal }
        }
    }
    function test_wheel() {
        pane.contentY = 0
        mouseWheel(pane, 60, 200, 0, -120)
        wait(350)
        console.log("one notch", pane.contentY)
        const step = pane.contentY
        compare(step, 108)
        for(let i=0;i<5;i++) mouseWheel(pane, 60, 200, 0, -120)
        wait(350)
        compare(pane.contentY, step*6)
        pane.contentY = 0
        mouseWheel(pane, 60, 30, 0, -120, Qt.NoButton, Qt.ShiftModifier)
        wait(300)
        compare(pane.contentY, 0)
        compare(strip.contentX, 140)
        mouseWheel(pane, 60, 30, -120, 0)
        wait(300)
        compare(strip.contentX, 280)
    }
}
