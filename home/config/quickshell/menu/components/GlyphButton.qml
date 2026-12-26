import QtQuick
import qs

// A bare glyph, dimmed until hovered or focused; accent when active (shuffle/loop on).
Clickable {
    id: btn
    property string glyph
    property int size: 22
    implicitWidth: Math.max(36, glyphText.implicitWidth + 14)
    implicitHeight: 36
    radius: 8
    color: hovered || activeFocus ? Style.surface : "transparent"
    Text {
        id: glyphText
        anchors.centerIn: parent
        text: btn.glyph
        textFormat: Text.PlainText
        color: btn.active ? Style.accent : Style.fg
        opacity: btn.hovered || btn.activeFocus || btn.active ? 1 : 0.7
        font.family: Style.iconFont
        font.pixelSize: btn.size
    }
}
