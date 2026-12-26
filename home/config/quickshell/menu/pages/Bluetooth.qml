import QtQuick
import QtQuick.Controls.Basic as C
import Quickshell.Bluetooth
import qs
import qs.components

Column {
    id: page
    spacing: 16
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool on: adapter?.enabled ?? false
    readonly property var devices: Bluetooth.devices.values
    readonly property var mine: devices.filter(d => d.paired || d.connected).sort((a, b) => b.connected - a.connected)
    readonly property var nearby: devices.filter(d => !d.paired && !d.connected && d.deviceName)
        .sort((a, b) => a.deviceName.localeCompare(b.deviceName))
    property var pairingWith: null

    // Scan while the page is open.
    Binding { target: page.adapter; property: "discovering"; value: true; when: page.on }
    // A freshly paired device is trusted (so it reconnects by itself) and connected.
    Connections {
        target: page.pairingWith
        function onPairedChanged() {
            if (!page.pairingWith?.paired) return
            page.pairingWith.trusted = true
            page.pairingWith.connect()
            page.pairingWith = null
        }
    }

    function glyph(d) {
        const i = d.icon ?? ""
        if (/headset|headphone/.test(i)) return 0xF02CB   // md-headphones
        if (/audio|speaker/.test(i)) return 0xF04C3       // md-speaker
        if (/phone/.test(i)) return 0xF011C               // md-cellphone
        if (/keyboard/.test(i)) return 0xF030C            // md-keyboard
        if (/mouse/.test(i)) return 0xF037D               // md-mouse
        if (/gaming|joystick/.test(i)) return 0xF0297     // md-gamepad-variant
        return 0xF00AF                                    // md-bluetooth
    }

    // A device row: icon, name over a status line, actions on the right; the row itself is the main action.
    component DeviceRow: Clickable {
        id: row
        property var device
        property string status
        property color statusColor: Style.dim
        property string extra // shown after the status, in extraColor
        property color extraColor: Style.dim
        default property alias actions: actionRow.data
        width: ListView.view ? ListView.view.width - 12 : 0
        height: 46; radius: 8
        Icon {
            x: 12; anchors.verticalCenter: parent.verticalCenter
            code: page.glyph(row.device)
            color: row.device.connected ? Style.accent : Style.fg
            font.pixelSize: 18
        }
        Column {
            x: 44; width: parent.width - 54 - actionRow.width
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Value { width: parent.width; text: row.device.deviceName || row.device.name || row.device.address }
            Row {
                spacing: 6
                Label { text: row.status; color: row.statusColor }
                Label { visible: row.extra !== ""; text: "· " + row.extra; color: row.extraColor }
            }
        }
        Row { id: actionRow; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 6 }
    }

    Item {
        width: parent.width; height: 40
        Title { anchors.verticalCenter: parent.verticalCenter; text: "Bluetooth" }
        Row {
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            spacing: 12
            Label { visible: page.adapter?.discovering ?? false; anchors.verticalCenter: parent.verticalCenter; text: "Scanning…" }
            OnOff { visible: !!page.adapter; anchors.verticalCenter: parent.verticalCenter; on: page.on; onToggled: value => page.adapter.enabled = value }
            SettingsLink { kcm: "kcm_bluetooth" }
        }
    }
    Label { visible: !page.on; text: page.adapter ? "Bluetooth is off" : "No Bluetooth adapter" }

    Section {
        visible: page.on
        title: "My devices"
        Label { visible: !page.mine.length; text: "No paired devices" }
        ListView {
            width: parent.width
            height: Math.min(contentHeight, 4 * 48)
            clip: true
            spacing: 2
            model: page.mine
            C.ScrollBar.vertical: Scroller {}
            delegate: DeviceRow {
                id: mineRow
                required property var modelData
                readonly property bool busy: modelData.state === BluetoothDeviceState.Connecting || modelData.state === BluetoothDeviceState.Disconnecting
                device: modelData
                active: modelData.connected
                tip: modelData.connected ? "Disconnect" : "Connect"
                status: busy ? (modelData.connected ? "Disconnecting…" : "Connecting…") : modelData.connected ? "Connected" : "Paired"
                statusColor: modelData.connected ? Style.accent : Style.dim
                extra: modelData.batteryAvailable ? "Battery " + Math.round(modelData.battery * 100) + "%" : ""
                extraColor: modelData.battery < 0.2 ? Style.bad : modelData.battery < 0.4 ? Style.warn : Style.dim
                onClicked: modelData.connected ? modelData.disconnect() : modelData.connect()
                Pill {
                    readonly property bool arming: Menu.confirming === "forget:" + mineRow.modelData.address
                    implicitHeight: 26; padding: 18; textSize: Style.tiny
                    label: arming ? "Click again to forget" : "Forget"
                    tone: arming ? "bad" : ""
                    tip: "Remove this pairing"
                    onClicked: if (Menu.confirm("forget:" + mineRow.modelData.address)) mineRow.modelData.forget()
                }
            }
        }
    }

    Section {
        id: avail
        visible: page.on
        title: "Available"
        Label { visible: !page.nearby.length; text: "Searching for devices…" }
        ListView {
            width: parent.width
            height: Math.max(0, Math.min(contentHeight, page.height - avail.y - 30))
            clip: true
            spacing: 2
            model: page.nearby
            C.ScrollBar.vertical: Scroller {}
            delegate: DeviceRow {
                id: nearRow
                required property var modelData
                device: modelData
                tip: modelData.pairing ? "Cancel pairing" : "Pair"
                status: modelData.pairing ? "Pairing…" : modelData.address
                onClicked: {
                    if (modelData.pairing) { modelData.cancelPair(); page.pairingWith = null }
                    else { page.pairingWith = modelData; modelData.pair() }
                }
                // Same action as the row; shown so the action is obvious, kept out of the Tab order.
                Pill {
                    focusable: false
                    implicitHeight: 26; padding: 18; textSize: Style.tiny
                    label: nearRow.modelData.pairing ? "Cancel" : "Pair"
                    onClicked: nearRow.clicked()
                }
            }
        }
    }
}
