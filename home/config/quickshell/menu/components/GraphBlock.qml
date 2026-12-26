import QtQuick
import qs
import qs.services

// Heading row (name, legend dots in the series' colours, current value) over a graph; clickable when given a tip.
Clickable {
    id: gb
    property string name
    property string value
    property color valueColor: Style.fg
    property var legend: [] // labels for values / values2
    property alias values: g.values
    property alias values2: g.values2
    property alias max: g.max
    property alias format: g.format
    property alias count: g.count
    property alias lineColor: g.color
    property alias graphHeight: g.height
    enabled: tip !== ""
    opacity: 1
    implicitHeight: gcol.implicitHeight + 12
    radius: 8
    Column {
        id: gcol
        x: 6; y: 6; width: parent.width - 12
        spacing: 6
        Item {
            width: parent.width; height: 18
            Value { id: gname; anchors.verticalCenter: parent.verticalCenter; text: gb.name; font.weight: Font.DemiBold }
            Row {
                x: gname.width + 14; anchors.verticalCenter: parent.verticalCenter
                spacing: 12
                Repeater {
                    model: gb.legend
                    Row {
                        required property string modelData
                        required property int index
                        spacing: 5
                        Rectangle { width: 8; height: 8; radius: 4; anchors.verticalCenter: parent.verticalCenter; color: parent.index ? Style.dim : g.color }
                        Label { text: parent.modelData }
                    }
                }
            }
            Value { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: gb.value; color: gb.valueColor }
        }
        Graph { id: g; width: parent.width; height: 80; count: SysMon.range }
    }
}
