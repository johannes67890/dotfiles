import QtQuick
import QtQuick.Controls.Basic as C
import qs
import qs.components
import qs.services

Column {
    spacing: 14
    Timer { interval: 5000; running: true; repeat: true; triggeredOnStart: true; onTriggered: Docker.refresh() }

    Row {
        width: parent.width
        Title { width: parent.width - lazy.width; text: "Docker"; anchors.verticalCenter: parent.verticalCenter }
        Pill { id: lazy; label: "Open lazydocker"; anchors.verticalCenter: parent.verticalCenter; onClicked: Menu.run(["ghostty", "-e", "lazydocker"]) }
    }
    Label { visible: !!Docker.error; width: parent.width; text: Docker.error; color: Style.bad; wrapMode: Text.Wrap }
    Label { visible: !Docker.error && Docker.containers.length === 0; text: "No containers" }
    ListView {
        width: parent.width
        height: Math.min(contentHeight, 480)
        clip: true
        spacing: 2
        model: Docker.containers
        C.ScrollBar.vertical: Scroller {}
        delegate: Clickable {
            id: row
            required property var modelData
            readonly property bool up: modelData.State === "running"
            // "Exited (137) 2 hours ago", "Up 3 days (unhealthy)": a non-zero exit or a failing health check is a problem.
            readonly property bool failed: /\bunhealthy\b/.test(modelData.Status) || /^Exited \((?!0\))\d+\)/.test(modelData.Status)
            width: ListView.view.width - 14; height: 52; radius: 8
            tip: "Open logs"
            onClicked: Menu.run(["ghostty", "-e", "docker", "logs", "-f", modelData.ID])
            Rectangle {
                x: 14; anchors.verticalCenter: parent.verticalCenter
                width: 8; height: 8; radius: 4
                color: row.failed ? Style.bad : row.up ? Style.ok : Style.dim
            }
            Value { x: 34; y: 9; width: parent.width - 34 - actions.width - 24; text: row.modelData.Names }
            Label {
                x: 34; y: 29; width: parent.width - 34 - actions.width - 24
                text: row.modelData.Image + " · " + row.modelData.Status
                color: row.failed ? Style.bad : Style.dim
            }
            Row {
                id: actions
                anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                Pill { visible: row.up; label: "Restart"; onClicked: Docker.act("restart", row.modelData.ID) }
                Pill { width: 70; label: row.up ? "Stop" : "Start"; onClicked: Docker.act(row.up ? "stop" : "start", row.modelData.ID) }
            }
        }
    }
}
