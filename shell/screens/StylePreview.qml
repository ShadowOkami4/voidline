import QtQuick

// A style as a miniature: the full desktop (DesktopMock) as a 1200 px wide
// screen, scaled down – the same parts as the desktop page; the bars keep
// their pixel size, so they read in a small card.
Rectangle {
    id: v
    property string style: "voidline"
    property string variant: "normal"
    property bool window: true
    readonly property real k: width / 1200
    implicitHeight: width * 10 / 16
    radius: 6 * width / 160
    color: Md.surfaceContainerLow
    clip: true
    layer.enabled: true
    layer.effect: RoundMask { radius: v.radius }
    DesktopMock {
        width: 1200
        height: v.k > 0 ? v.height / v.k : 750
        scale: v.k
        transformOrigin: Item.TopLeft
        style: v.style; variant: v.variant; window: v.window; panels: false
    }
}
