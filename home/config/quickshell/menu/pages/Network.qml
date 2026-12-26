import QtQuick
import QtQuick.Controls.Basic as C
import Quickshell.Networking
import qs
import qs.components
import qs.services

Column {
    id: page
    spacing: 16
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var networks: (wifi?.networks.values ?? [])
        .filter(n => n.name)
        .sort((a, b) => (b.connected - a.connected) || (b.signalStrength - a.signalStrength))
    property var asking: null // network waiting for a password
    onAskingChanged: pw.text = "" // never send one network's password to another
    property string failed: ""

    Binding { target: page.wifi; property: "scannerEnabled"; value: true; when: !!page.wifi }
    function pick(n) {
        failed = ""
        if (n.connected) { if (Menu.confirm("disconnect:" + n.name)) n.disconnect(); return }
        if (n.known || n.security === WifiSecurityType.Open) { n.connect(); asking = null }
        else asking = n
    }
    function back() {
        if (!asking) return false
        asking = null
        return true
    }

    component Heading: Value { font.pixelSize: Style.heading; font.weight: Font.DemiBold }

    Item {
        id: header
        width: parent.width; height: 40
        Title { anchors.verticalCenter: parent.verticalCenter; text: "Network" }
        SettingsLink { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; kcm: "kcm_networkmanagement" }
    }

    Column {
        id: wifiGroup
        width: parent.width
        spacing: 8
        Item {
            width: parent.width; height: onoff.height
            Heading { anchors.verticalCenter: parent.verticalCenter; text: "Wi-Fi" }
            OnOff { id: onoff; visible: !!page.wifi; anchors.right: parent.right; on: Networking.wifiEnabled; onToggled: value => Networking.wifiEnabled = value }
        }
        Label {
            visible: !page.wifi || !Networking.wifiEnabled || !page.networks.length
            text: !page.wifi ? "No Wi-Fi adapter" : !Networking.wifiEnabled ? "Wi-Fi is off" : "Searching for networks…"
        }
        ListView {
            visible: Networking.wifiEnabled && page.networks.length > 0
            width: parent.width
            // Whatever the VPN group leaves free.
            height: Math.max(80, Math.min(contentHeight, page.height - header.height - vpnGroup.height - onoff.height - 2 * page.spacing
                - (pwRow.visible ? pwRow.height + 8 : 0) - (failedText.visible ? failedText.height + 8 : 0) - 8))
            clip: true
            spacing: 2
            model: page.networks
            C.ScrollBar.vertical: Scroller {}
            delegate: Clickable {
                id: row
                required property var modelData
                readonly property var net: modelData
                readonly property real strength: net.signalStrength > 1 ? net.signalStrength / 100 : net.signalStrength
                readonly property bool open: net.security === WifiSecurityType.Open
                readonly property bool arming: Menu.confirming === "disconnect:" + net.name
                width: ListView.view.width - 12; height: 38; radius: 8
                active: net.connected
                tip: net.connected ? "Disconnect" : net.known || open ? "Connect" : "Connect with a password"
                onClicked: page.pick(net)
                Icon {
                    x: 10; anchors.verticalCenter: parent.verticalCenter
                    // md-wifi-strength-1..4
                    code: [0xF091F, 0xF0922, 0xF0925, 0xF0928][Math.min(3, Math.floor(row.strength * 4))]
                    color: row.net.connected ? Style.accent : Style.fg
                }
                Label { x: 34; width: 36; anchors.verticalCenter: parent.verticalCenter; text: Math.round(row.strength * 100) + "%" }
                Value { x: 74; width: parent.width - 84 - right.width; anchors.verticalCenter: parent.verticalCenter; text: row.net.name }
                Row {
                    id: right
                    anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                    spacing: 10
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: text !== ""
                        text: row.arming ? "Click again to disconnect" : row.net.connected ? "Connected"
                            : row.net.stateChanging ? "Connecting…" : row.net.known ? "Saved" : row.open ? "Open" : ""
                        color: row.arming ? Style.bad : row.net.connected ? Style.accent : Style.dim
                    }
                    Icon { visible: !row.net.known && !row.open && !row.net.connected; anchors.verticalCenter: parent.verticalCenter; code: 0xF033E; color: Style.dim; font.pixelSize: 13 } // md-lock
                    Pill {
                        readonly property bool arming: Menu.confirming === "forget:" + row.net.name
                        visible: row.net.known
                        anchors.verticalCenter: parent.verticalCenter
                        implicitHeight: 26; padding: 18; textSize: Style.tiny
                        label: arming ? "Click again to forget" : "Forget"
                        tone: arming ? "bad" : ""
                        tip: "Forget this network"
                        onClicked: if (Menu.confirm("forget:" + row.net.name)) row.net.forget()
                    }
                }
                Connections { target: row.net; function onConnectionFailed(reason) { page.failed = "Could not connect to " + row.net.name } }
            }
        }
        Row {
            id: pwRow
            visible: !!page.asking
            width: parent.width
            spacing: 10
            SearchBox {
                id: pw
                width: parent.width - join.width - 10
                code: 0xF033E // md-lock
                field.echoMode: TextInput.Password
                field.focus: !!page.asking
                placeholder: "Password for " + (page.asking?.name ?? "")
                onAccepted: if (join.enabled) join.clicked()
            }
            Pill {
                id: join
                implicitHeight: 42
                label: "Join"
                enabled: pw.text.length >= 8 // WPA minimum
                onClicked: { page.asking.connectWithPsk(pw.text); pw.text = ""; page.asking = null }
            }
        }
        Label { id: failedText; visible: !!page.failed; text: page.failed; color: Style.bad }
    }

    Column {
        id: vpnGroup
        width: parent.width
        spacing: 8
        Heading { text: "VPN" }
        IpStatus {}
        Label { x: 10; text: "Kill switch " + (Vpn.killSwitch ? "on" : "off") }
        Pill { visible: !!Vpn.name; label: "Disconnect"; tone: "bad"; onClicked: Vpn.disconnect() }
    }
}
