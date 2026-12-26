import QtQuick
import qs

// "label ........ value" row; with `copy` set, clicking copies it. Hidden while the value is empty.
Clickable {
    id: row
    property string key
    property string value
    property string copy: ""
    width: parent ? parent.width : 0
    height: 30; radius: 8
    visible: value !== ""
    enabled: copy !== ""
    opacity: 1
    tip: "Copy " + copy
    onClicked: Menu.copy(copy)
    Label { x: 10; width: parent.width - val.width - 30; anchors.verticalCenter: parent.verticalCenter; text: row.key }
    Value { id: val; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; text: row.value }
}
