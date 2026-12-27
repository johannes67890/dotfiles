import QtQuick
import QtQuick.Controls.Basic as C
import qs

// Base for anything clickable: mouse, Tab focus (accent ring), Enter/Space, and an optional hover tip.
// Flat at rest; a fill only on hover/focus, the soft accent when active.
Rectangle {
    id: root
    property bool active: false
    property bool focusable: true
    property string tip: ""
    property bool tipBeside: false // tip to the right instead of below (sidebar icons)
    property int cursor: Qt.PointingHandCursor
    readonly property bool hovered: mouse.containsMouse
    signal clicked

    activeFocusOnTab: focusable && enabled
    opacity: enabled ? 1 : 0.4
    color: active ? Style.accentSoft : hovered || activeFocus ? Style.surface : "transparent"
    border.width: activeFocus ? 2 : 0
    border.color: Style.accent
    Behavior on color { ColorAnimation { duration: 100 } }
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Keys.onSpacePressed: clicked()
    // As a list delegate: keep the focused row in view while Tab / j k walk the list.
    onActiveFocusChanged: if (activeFocus && ListView.view) ListView.view.positionViewAtIndex(ListView.view.indexAt(x, y), ListView.Contain)

    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; cursorShape: root.cursor; onClicked: root.clicked() }

    // Created only while pointed at, so long lists don't carry a popup per row.
    Loader {
        active: root.tip !== "" && (root.hovered || root.activeFocus)
        sourceComponent: C.ToolTip {
            visible: true
            delay: 450
            x: root.tipBeside ? root.width + 10 : 0
            y: root.tipBeside ? (root.height - height) / 2 : root.height + 4
            text: root.tip
            padding: 6
            contentItem: Text { text: root.tip; textFormat: Text.PlainText; color: Style.fg; font.family: Style.font; font.pixelSize: Style.small }
            background: Rectangle { color: Style.surfaceHi; radius: 6 }
        }
    }
}
