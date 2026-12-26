import QtQuick
import qs

// Gear that opens the matching KDE System Settings module.
IconButton {
    property string kcm
    size: 34
    code: 0xF0493 // md-cog
    tip: "Open in System Settings"
    onClicked: Menu.run(["systemsettings", kcm])
}
