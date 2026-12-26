import QtQuick
import qs

// A group: optional heading, then its content. No box; a hairline above only when `divider` separates it from unrelated groups.
Item {
    id: section
    default property alias content: col.data
    property string title: ""
    property bool divider: false
    width: parent ? parent.width : 0
    implicitHeight: col.implicitHeight + (divider ? 17 : 0)
    Rectangle { visible: section.divider; width: parent.width; height: 1; color: Style.line }
    Column {
        id: col
        y: section.divider ? 17 : 0
        width: parent.width
        spacing: 10
        Text {
            visible: section.title !== ""
            text: section.title
            textFormat: Text.PlainText
            color: Style.fg
            font.family: Style.font
            font.pixelSize: Style.heading
            font.weight: Font.DemiBold
        }
    }
}
