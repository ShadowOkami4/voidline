import QtTest
import "../shell/services/TabletMapping.js" as Mapping

TestCase {
    name: "TabletMapping"
    readonly property var displays: Mapping.parse([
        "0: Virtual Display (4480x2520@<0, 0>)",
        "2: DP-2 GAM PD156 0x01010101 (DP-2) (1920x1080@<2560, 1440>)"
    ].join("\n"))

    function test_modes() {
        const artist = Mapping.target(displays, "DP-2", "artist")
        const mouse = Mapping.target(displays, "DP-2", "absolute")
        compare(artist, {Width:4480, Height:2520, X:2240, Y:1260, Rotation:0})
        compare(mouse, {Width:1920, Height:1080, X:3520, Y:1980, Rotation:0})
        compare(Mapping.target(displays, "", "absolute"), artist)
        verify(!Mapping.matches(mouse, artist))
        verify(!Mapping.matches(Object.assign({}, mouse, {X:3200}), mouse))
        verify(!Mapping.matches(Object.assign({}, mouse, {Rotation:180}), mouse))
    }
    function test_missing() {
        compare(Mapping.target(displays, "DP-9", "artist"), null)
        compare(Mapping.target(displays, "DP-2", "relative"), null)
        verify(!Mapping.matches(null, null))
    }
}
