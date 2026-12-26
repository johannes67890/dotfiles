import QtQuick
import qs

// Small state tag; tone: ok | warn | bad | accent | "" (neutral).
Rectangle {
    id: badge
    property alias text: badgeText.text
    property string tone: ""
    readonly property color toneColor: ({ ok: Style.ok, warn: Style.warn, bad: Style.bad, accent: Style.accent })[tone] ?? Style.dim
    width: badgeText.implicitWidth + 14; height: 20; radius: 6
    color: Qt.alpha(toneColor, 0.16)
    Text {
        id: badgeText
        anchors.centerIn: parent
        textFormat: Text.PlainText
        color: badge.toneColor
        font.family: Style.font
        font.pixelSize: Style.tiny
        font.weight: Font.Bold
        font.letterSpacing: 0.6
    }
}
