import QtQuick
import qs
import qs.services
import "../services/history.js" as History

// Heading row (name, legend dots in the series' colours, current value) over a graph and its low / average / peak.
// While pointed at, the heading shows the time and value under the cursor. Opens something when given a tip.
Clickable {
    id: gb
    property string name
    property string value
    property color valueColor: Style.fg
    property var legend: [] // labels for v / v2
    property alias points: g.points
    property alias span: g.span
    property alias gap: g.gap
    property alias max: g.max
    property alias format: g.format
    property alias bands: g.bands
    property alias guides: g.guides
    property alias graphHeight: g.height
    readonly property var stats: History.stats(g.points, g.gap)
    cursor: tip ? Qt.PointingHandCursor : Qt.ArrowCursor
    color: tip && (hovered || activeFocus) ? Style.surface : "transparent"
    Keys.onLeftPressed: g.step(-1)
    Keys.onRightPressed: g.step(1)
    onActiveFocusChanged: if (!activeFocus) g.cursorX = -1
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
            Value { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: g.readout || gb.value; color: g.readout ? Style.fg : gb.valueColor }
        }
        Graph { id: g; width: parent.width; height: 80; span: SysMon.range; gap: SysMon.gap }
        Item {
            width: parent.width; height: 13
            Label { font.pixelSize: Style.tiny; text: gb.stats ? g.clock(g.end - g.span) : "No readings yet" }
            Label {
                anchors.right: parent.right
                font.pixelSize: Style.tiny
                font.features: { "tnum": 1 }
                text: !gb.stats ? "" : gb.legend.length ? "Peak " + g.format(gb.stats.peak) + "  " + g.format(gb.stats.peak2)
                    : "Low " + g.format(gb.stats.low) + "   Average " + g.format(gb.stats.avg) + "   Peak " + g.format(gb.stats.peak)
            }
        }
    }
}
