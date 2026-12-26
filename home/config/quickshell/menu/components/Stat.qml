import QtQuick
import qs

// Label over value; clickable when given a tip.
Clickable {
    id: st
    property string name
    property string value
    property color valueColor: Style.fg
    enabled: tip !== ""
    opacity: 1
    implicitHeight: statCol.implicitHeight + 8
    radius: 6
    Column {
        id: statCol
        x: 6; y: 4; width: parent.width - 12
        spacing: 2
        Label { width: parent.width; text: st.name }
        Value { width: parent.width; text: st.value; color: st.valueColor }
    }
}
