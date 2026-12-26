import QtQuick
import qs
import qs.services

// VPN state (click: open Proton VPN) and the public IP; the real IP (last seen off the VPN) only on request.
// IP rows copy their address on click.
Column {
    id: ip
    property bool reveal: false
    width: parent ? parent.width : 0
    spacing: 2

    Clickable {
        width: parent.width; height: 36; radius: 8
        tip: "Open Proton VPN"
        onClicked: Menu.run(["protonvpn-app"])
        Icon {
            x: 10; anchors.verticalCenter: parent.verticalCenter
            code: Vpn.name ? 0xF05E0 : 0xF0159 // md-check-circle / md-close-circle
            color: Vpn.name ? Style.ok : Style.bad
        }
        Value {
            x: 36; width: parent.width - 46; anchors.verticalCenter: parent.verticalCenter
            text: Vpn.name ? "Protected · " + Vpn.name : "Not protected"
            font.weight: Font.DemiBold
        }
    }
    CopyRow { key: Vpn.name ? "Visible IP (VPN)" : "Public IP"; value: Vpn.publicIp || "Checking…"; copy: Vpn.publicIp === "Unavailable" ? "" : Vpn.publicIp }
    Row {
        visible: !!Vpn.name
        width: parent.width
        spacing: 4
        CopyRow {
            width: parent.width - eye.width - 4
            key: "Original IP"
            value: !ip.reveal ? "Hidden" : Settings.realIp
                ? Settings.realIp + " · seen " + Style.ago((Date.now() - Settings.realIpSeen) / 1000) + " ago"
                : "Not seen yet (checked while off the VPN)"
            copy: ip.reveal ? Settings.realIp : "" // no tip or copy while hidden
        }
        IconButton {
            id: eye
            size: 32
            code: ip.reveal ? 0xF0209 : 0xF0208 // md-eye-off / md-eye
            tip: ip.reveal ? "Hide original IP" : "Show original IP"
            onClicked: ip.reveal = !ip.reveal
        }
    }
}
