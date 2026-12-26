import QtQuick
import qs

// Segmented control; `current` is the selected id. fromMenu: also follow a tab asked for over IPC (menu open page/tab).
Rectangle {
    id: tabs
    property var model: [] // [{ id, label }]
    property string current: model.length ? model[0].id : ""
    property bool fromMenu: false
    implicitWidth: row.implicitWidth + 6
    implicitHeight: 32
    radius: 9
    color: Style.surface

    function useMenuTab() {
        if (!fromMenu) return
        if (!model.some(t => t.id === Menu.tab)) return // meant for another page
        current = Menu.tab
        Menu.tab = "" // so it doesn't stick to later visits
    }
    Component.onCompleted: useMenuTab()
    Connections { target: Menu; function onTabChanged() { tabs.useMenuTab() } }

    Row {
        id: row
        x: 3; anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        Repeater {
            model: tabs.model
            Pill {
                required property var modelData
                label: modelData.label
                padding: 22
                implicitHeight: 26
                radius: 7
                active: tabs.current === modelData.id
                color: active ? Style.accentSoft : hovered || activeFocus ? Style.surfaceHi : "transparent"
                onClicked: tabs.current = modelData.id
            }
        }
    }
}
