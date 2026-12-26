import QtQuick
import qs

// Primary text. Plain text only: these show mail subjects and Wi-Fi/Bluetooth names, and rich text would load images.
Text {
    textFormat: Text.PlainText
    color: Style.fg
    font.family: Style.font
    font.pixelSize: Style.body
    font.features: { "tnum": 1 }
    elide: Text.ElideRight
}
