import QtQuick
import QtQuick.Controls.Basic as C
import qs

// Thin vertical scroll bar for a ListView / Flickable: `ScrollBar.vertical: Scroller {}`.
// Shown whenever the content overflows; brightens while hovered or dragged.
C.ScrollBar {
    id: bar
    policy: size < 1 ? C.ScrollBar.AlwaysOn : C.ScrollBar.AlwaysOff
    width: 10
    padding: 3
    background: null
    contentItem: Rectangle {
        implicitWidth: 4
        radius: 2
        color: bar.pressed ? Style.fg : bar.hovered ? Style.dim : Qt.alpha(Style.fg, 0.22)
    }
}
