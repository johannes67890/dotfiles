import QtQuick
import qs

// 0..1 fill; `color` defaults to the accent, Style.level(value) for load-style bars.
Item {
    id: bar
    property real value: 0
    property color color: Style.accent
    implicitHeight: 4
    Rectangle { anchors.fill: parent; radius: 2; color: Style.surfaceHi }
    Rectangle { width: parent.width * Math.max(0, Math.min(1, bar.value)); height: parent.height; radius: 2; color: bar.color }
}
