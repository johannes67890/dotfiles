import QtQuick
import qs
import qs.components
import qs.services

Column {
    id: page
    spacing: 20

    readonly property var shutdown: ["busctl", "--user", "call", "org.kde.Shutdown", "/Shutdown", "org.kde.Shutdown"]
    readonly property var actions: [
        { id: "lock", label: "Lock", code: 0xF033E, cmd: ["loginctl", "lock-session"] },
        { id: "sleep", label: "Sleep", code: 0xF0904, cmd: ["systemctl", "suspend"] },
        { id: "logout", label: "Log out", code: 0xF0343, cmd: shutdown.concat("logout"), ask: true },
        { id: "reboot", label: "Reboot", code: 0xF0709, cmd: shutdown.concat("logoutAndReboot"), ask: true },
        { id: "off", label: "Shut down", code: 0xF0425, cmd: shutdown.concat("logoutAndShutdown"), ask: true }
    ]

    Item {
        width: page.width; height: title.height
        Title { id: title; text: "Session" }
        Label { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: "Up " + Style.ago(SysMon.uptime) }
    }
    Row {
        spacing: 8
        Repeater {
            model: page.actions
            Clickable {
                id: tile
                required property var modelData
                readonly property bool asking: Menu.confirming === modelData.id
                width: (page.width - 32) / 5; height: 120; radius: 12
                color: asking ? Qt.alpha(Style.bad, 0.18) : hovered || activeFocus ? Style.surface : "transparent"
                onClicked: if (!modelData.ask || Menu.confirm(modelData.id)) Menu.run(modelData.cmd)
                Column {
                    anchors.centerIn: parent
                    width: parent.width - 16
                    spacing: 10
                    Icon { anchors.horizontalCenter: parent.horizontalCenter; code: tile.modelData.code; font.pixelSize: 26; color: tile.asking ? Style.bad : Style.fg }
                    Value {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: tile.asking ? "Click again to " + tile.modelData.label.toLowerCase() : tile.modelData.label
                        color: tile.asking ? Style.bad : Style.fg
                    }
                }
            }
        }
    }
}
