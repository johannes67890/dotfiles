import QtQuick
import qs

// One bar per day for how long a full charge lasted. days: History.perDay(). Hover or Left / Right shows a day in the heading.
Clickable {
    id: db
    property var days: []
    property string value                  // heading value while no day is pointed at
    property real average: 0               // seconds; a line across the bars, 0 = none
    property int picked: -1
    readonly property real ceiling: Math.ceil(days.reduce((m, d) => Math.max(m, d.life ?? 0), 3600) / 3600) * 3600
    function describe(d) {
        const day = Qt.formatDate(new Date(d.t * 1000), "ddd d MMM") + "   "
        if (!d.used) return day + "No battery use recorded"
        return day + (d.life ? Style.duration(d.life) + " per charge" : "Too little use to tell")
            + "   " + Style.duration(d.seconds) + " on battery, " + Math.round(d.used) + "% used"
    }
    cursor: Qt.ArrowCursor
    color: "transparent"
    radius: 8
    implicitHeight: col.implicitHeight + 12
    Keys.onLeftPressed: picked = picked < 0 ? days.length - 1 : Math.max(0, picked - 1)
    Keys.onRightPressed: picked = Math.min(days.length - 1, picked + 1)
    onActiveFocusChanged: if (!activeFocus) picked = -1
    onDaysChanged: picked = -1
    Column {
        id: col
        x: 6; y: 6; width: parent.width - 12
        spacing: 6
        Item {
            width: parent.width; height: 18
            Value { anchors.verticalCenter: parent.verticalCenter; text: "Full charge per day"; font.weight: Font.DemiBold }
            Value { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: db.days[db.picked] ? db.describe(db.days[db.picked]) : db.value }
        }
        Item {
            id: plot
            width: parent.width; height: 120
            readonly property real slot: width / Math.max(1, db.days.length)
            readonly property int y0: 12
            function yOf(s) { return y0 + (height - y0) * (1 - s / db.ceiling) }
            Label { x: 2; y: -2; font.pixelSize: Style.tiny; text: db.ceiling / 3600 + " h" }
            Repeater {
                model: [0, 0.5, 1]
                Rectangle { required property real modelData; y: Math.min(plot.height - 1, plot.yOf(db.ceiling * modelData)); width: plot.width; height: 1; color: Style.line }
            }
            Repeater {
                model: db.days
                Item {
                    id: bar
                    required property var modelData
                    required property int index
                    x: index * plot.slot; width: plot.slot; height: plot.height
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(28, parent.width - 4)
                        y: plot.yOf(bar.modelData.life ?? 0); height: plot.height - y
                        topLeftRadius: 4; topRightRadius: 4
                        color: Style.accent
                        opacity: db.picked < 0 || db.picked === bar.index ? 1 : 0.45
                    }
                }
            }
            Rectangle { visible: db.average > 0 && db.average < db.ceiling; y: Math.round(plot.yOf(db.average)); width: plot.width; height: 1; color: Style.fg; opacity: 0.5 }
            HoverHandler {
                onPointChanged: if (hovered) db.picked = Math.max(0, Math.min(db.days.length - 1, Math.floor(point.position.x / plot.slot)))
                onHoveredChanged: if (!hovered) db.picked = -1
            }
        }
        Item {
            width: parent.width; height: 13
            Repeater {
                model: db.days
                Label {
                    required property var modelData
                    required property int index
                    visible: db.days.length <= 7 || (db.days.length - 1 - index) % 5 === 0
                    x: Math.max(0, Math.min(plot.width - width, (index + 0.5) * plot.slot - width / 2))
                    font.pixelSize: Style.tiny
                    text: Qt.formatDate(new Date(modelData.t * 1000), db.days.length <= 7 ? "ddd d" : "d MMM")
                }
            }
        }
    }
}
