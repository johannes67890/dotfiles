import QtQuick
import qs

// A switch: accent track when on.
Clickable {
    id: sw
    property bool on
    signal toggled(bool value)
    width: 46; height: 26; radius: 13
    color: on ? Style.accent : hovered || activeFocus ? Style.surfaceHi : Style.surface
    onClicked: toggled(!on)
    Rectangle {
        width: 20; height: 20; radius: 10
        anchors.verticalCenter: parent.verticalCenter
        x: sw.on ? parent.width - width - 3 : 3
        color: sw.on ? Style.bg : Style.dim
        Behavior on x { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
    }
}
