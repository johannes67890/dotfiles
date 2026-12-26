import QtQuick
import QtQuick.Controls.Basic as C
import Quickshell.Services.Pipewire
import qs
import qs.components

// Devices on the left, per-app volumes on the right.
Item {
    id: page
    // Hardware devices (not app streams): sinks are outputs, the rest inputs.
    readonly property var devices: Pipewire.nodes.values.filter(n => n.audio && !n.isStream)
    // Playback streams: in Quickshell a stream that receives samples (isSink) is an app's output (Stream/Output/Audio).
    readonly property var apps: Pipewire.nodes.values.filter(n => n.audio && n.isStream && n.isSink)
    // Bound nodes keep their volume, mute and properties live.
    PwObjectTracker { objects: page.devices.concat(page.apps) }

    function label(n) { return n ? (n.description || n.nickname || n.name) : "" }

    // Name, mute, then volume slider and % (click toggles mute too).
    component Volume: Column {
        id: vol
        property var node
        property string name
        readonly property var audio: node?.audio ?? null
        readonly property bool muted: audio?.muted ?? false
        function toggleMute() { audio.muted = !muted }
        width: parent ? parent.width : 0
        spacing: 4
        Item {
            width: parent.width; height: 28
            Value { width: parent.width - mute.width - 10; anchors.verticalCenter: parent.verticalCenter; text: vol.name }
            Pill {
                id: mute
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                implicitHeight: 26; padding: 20; textSize: Style.tiny
                enabled: !!vol.node?.ready
                label: vol.muted ? "Muted" : "Mute"
                tone: vol.muted ? "bad" : ""
                tip: vol.muted ? "Unmute" : "Mute"
                onClicked: vol.toggleMute()
            }
        }
        Row {
            width: parent.width
            spacing: 8
            Slider {
                width: parent.width - pct.width - 8; anchors.verticalCenter: parent.verticalCenter
                enabled: !!vol.node?.ready
                value: Math.min(1, vol.audio?.volume ?? 0)
                color: vol.muted ? Style.bad : Style.accent
                onMoved: v => vol.audio.volume = v
            }
            Clickable {
                id: pct
                width: 50; height: 26; radius: 6
                focusable: false // the Mute pill is the keyboard stop
                enabled: !!vol.node?.ready
                tip: vol.muted ? "Unmute" : "Mute"
                onClicked: vol.toggleMute()
                Value {
                    anchors.centerIn: parent
                    text: Math.round((vol.audio?.volume ?? 0) * 100) + "%"
                    color: vol.muted ? Style.bad : Style.fg
                }
            }
        }
    }

    component Device: Section {
        id: dev
        property var current // the default device
        property var list
        property string none
        signal pick(var node)
        Volume { node: dev.current; name: page.label(dev.current) || dev.none }
        ListView {
            visible: dev.list.length > 1
            width: parent.width
            height: Math.min(contentHeight, 4 * 32 - 2)
            clip: true
            spacing: 2
            model: dev.list
            C.ScrollBar.vertical: Scroller {}
            delegate: Clickable {
                id: devRow
                required property var modelData
                width: ListView.view.width - 12; height: 30; radius: 8
                active: modelData === dev.current
                tip: active ? "" : "Use this device"
                onClicked: dev.pick(modelData)
                Value { x: 10; width: parent.width - 80; anchors.verticalCenter: parent.verticalCenter; text: page.label(devRow.modelData); font.pixelSize: Style.small }
                Label {
                    anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                    text: devRow.modelData.audio?.muted ? "Muted" : devRow.active ? "In use" : ""
                    color: devRow.modelData.audio?.muted ? Style.bad : Style.accent
                }
            }
        }
    }

    Item {
        id: header
        width: parent.width; height: 40
        Title { anchors.verticalCenter: parent.verticalCenter; text: "Audio" }
        Row {
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            Pill { anchors.verticalCenter: parent.verticalCenter; label: "EasyEffects"; tip: "Open EasyEffects"; onClicked: Menu.run(["easyeffects"]) }
            SettingsLink { kcm: "kcm_pulseaudio" }
        }
    }

    Column {
        id: left
        y: header.height + 16
        width: Math.round(parent.width * 0.55)
        spacing: 20
        Device {
            title: "Output"
            none: "No output device"
            current: Pipewire.defaultAudioSink
            list: page.devices.filter(n => n.isSink)
            onPick: node => Pipewire.preferredDefaultAudioSink = node
        }
        Device {
            title: "Input"
            none: "No input device"
            current: Pipewire.defaultAudioSource
            list: page.devices.filter(n => !n.isSink)
            onPick: node => Pipewire.preferredDefaultAudioSource = node
        }
    }

    Section {
        id: appGroup
        x: left.width + 32
        y: left.y
        width: parent.width - x
        title: "Apps"
        Label { visible: !page.apps.length; text: "No apps are playing sound" }
        ListView {
            width: parent.width
            height: page.height - appGroup.y - 30
            clip: true
            spacing: 14
            model: page.apps
            C.ScrollBar.vertical: Scroller {}
            delegate: Volume {
                required property var modelData
                width: ListView.view.width - 12
                node: modelData
                name: modelData.properties["application.name"] || page.label(modelData)
            }
        }
    }
}
