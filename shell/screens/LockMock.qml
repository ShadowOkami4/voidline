import QtQuick
import qs.widgets

// The lock screen (shell/panels/LockScreen.qml), redone. Same parts as now:
// the wallpaper playing, the clock, the lock and the password field, a
// status line (how many notifications wait – never what they say), and the
// widgets in zones around it. Now the clock and the widgets are the ones from
// the widget page, and the lock is a cookie that turns while it checks.
// The password field is only a picture here: nothing can be typed into it.
Item {
    id: l
    width: 1920; height: 1200

    // the wallpaper, playing (Proto.lockLive), under a soft shade
    Rectangle { anchors.fill: parent; color: "#000000" }
    Image {
        anchors.fill: parent
        source: Proto.wallpaper ? "file://" + Proto.wallpaper : ""
        sourceSize.width: 1920
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: Md.alpha(Md.scrim, .2) }
            GradientStop { position: .55; color: Md.alpha(Md.scrim, .35) }
            GradientStop { position: 1; color: Md.alpha(Md.scrim, .7) }
        }
    }

    // ---- top: the live wallpaper badge, the mark ----
    Row {
        x: 40; y: 36; spacing: 12
        LogoMark { size: 36; anchors.verticalCenter: parent.verticalCenter }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: lb.implicitWidth + 24; height: 36; radius: 18
            color: Md.alpha(Md.surfaceContainerHigh, .8)
            Row { id: lb; anchors.centerIn: parent; spacing: 8
                Icon { name: Proto.lockLive ? "motion_photos_on" : "image"; size: 18; filled: true; color: Md.primary; anchors.verticalCenter: parent.verticalCenter }
                Txt { role: "labelLarge"; color: Md.surfaceInk; anchors.verticalCenter: parent.verticalCenter
                    text: Proto.lockLive ? Proto.t("Hintergrund läuft weiter") : Proto.t("Standbild") } }
        }
    }
    Row {   // top right: what is on, as quiet icons
        anchors { right: parent.right; rightMargin: 40; top: parent.top; topMargin: 36 }
        spacing: 8
        Repeater {
            model: ["wifi", "bluetooth", "volume_up", "keyboard"]
            Rectangle {
                required property string modelData
                width: 36; height: 36; radius: 18; color: Md.alpha(Md.surfaceContainerHigh, .8)
                Icon { anchors.centerIn: parent; name: parent.modelData; size: 18; filled: true; color: Md.surfaceInk }
            }
        }
        Rectangle {
            width: 52; height: 36; radius: 18; color: Md.alpha(Md.surfaceContainerHigh, .8)
            Txt { anchors.centerIn: parent; role: "labelLarge"; emphasized: true; text: "DE" }
        }
    }

    // ---- middle: the clock, the lock, the password ----
    Column {
        id: mid
        anchors.horizontalCenter: parent.horizontalCenter
        y: 150
        spacing: 36
        WClock { anchors.horizontalCenter: parent.horizontalCenter; variant: "stacked"; scale: 1.15; transformOrigin: Item.Top }
        Item { width: 1; height: 10 }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 16
            Blob {   // the lock: a cookie; it turns while the password is checked
                size: 72; lobes: 9; fill: Md.primaryContainer
                anchors.verticalCenter: parent.verticalCenter
                Icon { anchors.centerIn: parent; name: "lock"; size: 32; filled: true; color: Md.primaryContainerInk }
            }
            Rectangle {   // a picture of the field, not a real one
                width: 460; height: 72; radius: 36
                color: Md.alpha(Md.surfaceContainerHighest, .9)
                border.width: 2; border.color: Md.primary
                Txt { x: 28; anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; text: Proto.t("Passwort"); color: Md.surfaceVariantInk }
                Rectangle {
                    anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    width: 56; height: 56; radius: Md.cornerL; color: Md.primary
                    Icon { anchors.centerIn: parent; name: "arrow_forward"; size: 26; color: Md.primaryInk }
                }
            }
        }
        // status: counts only
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8
            Repeater {
                model: [{ i: "notifications", t: Proto.t("3 Benachrichtigungen · Inhalt verborgen") }]
                Rectangle {
                    required property var modelData
                    width: sr.implicitWidth + 28; height: 36; radius: 18
                    color: Md.alpha(Md.surfaceContainerHigh, .8)
                    Row { id: sr; anchors.centerIn: parent; spacing: 8
                        Icon { name: parent.parent.modelData.i; size: 18; filled: true; color: Md.primary; anchors.verticalCenter: parent.verticalCenter }
                        Txt { role: "labelLarge"; text: parent.parent.modelData.t; anchors.verticalCenter: parent.verticalCenter } }
                }
            }
        }
    }

    // ---- the zones: widgets left and right, at the bottom ----
    WMedia { x: 60; anchors { bottom: parent.bottom; bottomMargin: 60 } variant: "wide" }
    Column {
        anchors { right: parent.right; rightMargin: 60; bottom: parent.bottom; bottomMargin: 60 }
        spacing: 16
        WWeather { variant: "now"; opts: ({ place: false }) }
        WAgenda { variant: "today" }
    }

    // bottom middle: what the keys do
    Txt {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 40 }
        role: "labelLarge"; color: "#FFFFFF"; opacity: .7
        text: Proto.t("Enter entsperrt · Esc leert das Feld")
    }
}
