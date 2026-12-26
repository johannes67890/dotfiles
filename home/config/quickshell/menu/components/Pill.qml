import QtQuick
import qs

// A text button: a filled surface, the soft accent when active; tone "bad" for confirms and destructive actions.
Clickable {
    id: pill
    property string label
    property string tone: ""
    property int textSize: Style.small
    property int padding: 28
    readonly property color toneColor: tone === "bad" ? Style.bad : Style.accent
    implicitHeight: 30
    implicitWidth: text.implicitWidth + padding
    radius: 8
    color: tone ? Qt.alpha(toneColor, hovered ? 0.28 : 0.18) : active ? Style.accentSoft : hovered || activeFocus ? Style.surfaceHi : Style.surface

    Text {
        id: text
        anchors.centerIn: parent
        text: pill.label
        textFormat: Text.PlainText
        color: pill.tone || pill.active ? pill.toneColor : Style.fg
        font.family: Style.font
        font.pixelSize: pill.textSize
        font.weight: Font.DemiBold
    }
}
