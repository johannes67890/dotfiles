import QtQuick
import qs

// The search field: icon, text, a status on the right; ↑/↓/Enter come out as signals, Esc clears then lets go.
Rectangle {
    id: box
    property alias text: input.text
    property alias placeholder: input.placeholder
    property alias field: input
    property string status: ""
    property int code: 0xF0349 // md-magnify
    signal moved(int delta)
    signal accepted
    implicitHeight: 42
    radius: 10
    color: Style.surface
    border.width: input.activeFocus ? 2 : 0
    border.color: Style.accent
    MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onClicked: input.forceActiveFocus() }
    Icon { x: 14; anchors.verticalCenter: parent.verticalCenter; code: box.code; color: input.activeFocus ? Style.accent : Style.dim; font.pixelSize: 15 }
    Field {
        id: input
        x: 42; width: parent.width - 56 - statusText.width
        anchors.verticalCenter: parent.verticalCenter
        font.pixelSize: Style.body
        Keys.onDownPressed: box.moved(1)
        Keys.onUpPressed: box.moved(-1)
        Keys.onReturnPressed: box.accepted()
        Keys.onEnterPressed: box.accepted()
        Keys.onEscapePressed: event => { if (text) text = ""; else event.accepted = false }
    }
    Label {
        id: statusText
        anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
        text: box.status
    }
}
