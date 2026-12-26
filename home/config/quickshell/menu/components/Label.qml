import QtQuick
import qs

// Secondary text. Plain text only: these show mail subjects and Wi-Fi/Bluetooth names, and rich text would load images.
Text {
    textFormat: Text.PlainText
    color: Style.dim
    font.family: Style.font
    font.pixelSize: Style.small
    font.weight: Font.Medium
    elide: Text.ElideRight
}
