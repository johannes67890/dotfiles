import QtQuick
import qs

Text {
    property int code
    text: String.fromCodePoint(code)
    color: Style.fg
    font.family: Style.iconFont
    font.pixelSize: 16
}
