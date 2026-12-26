import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs
import qs.components
import qs.services

Column {
    id: page
    spacing: 18
    readonly property var bat: UPower.displayDevice
    readonly property bool hasBattery: bat.isLaptopBattery
    readonly property bool charging: bat.state === UPowerDeviceState.Charging
    property real brightness: 0 // 0..1
    property real maxBrightness: 10000 // replaced by what KDE reports
    property bool hasBrightness: false

    // KDE's own brightness API, so its OSD and settings stay in sync.
    Process {
        running: true
        command: ["busctl", "--user", "get-property", "org.kde.ScreenBrightness", "/org/kde/ScreenBrightness/display0", "org.kde.ScreenBrightness.Display", "Brightness", "MaxBrightness"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split(/\s+/)
                if (!(Number(f[3]) > 0)) return // no KDE-controlled display (e.g. external monitors only)
                page.maxBrightness = Number(f[3]); page.brightness = Number(f[1]) / page.maxBrightness; page.hasBrightness = true
            }
        }
    }
    Component.onCompleted: if (hasBattery) BatteryHistory.refresh()
    function setBrightness(v) {
        brightness = Math.max(0.01, v)
        Quickshell.execDetached(["busctl", "--user", "call", "org.kde.ScreenBrightness", "/org/kde/ScreenBrightness/display0",
            "org.kde.ScreenBrightness.Display", "SetBrightness", "iu", String(Math.round(brightness * maxBrightness)), "0"])
    }

    Row {
        width: parent.width
        Title { width: parent.width - links.width; text: "Power & display"; anchors.verticalCenter: parent.verticalCenter }
        Row {
            id: links
            spacing: 8
            anchors.verticalCenter: parent.verticalCenter
            Pill { label: "Display settings"; anchors.verticalCenter: parent.verticalCenter; onClicked: Menu.run(["systemsettings", "kcm_kscreen"]) }
            SettingsLink { kcm: "kcm_powerdevilprofilesconfig"; tip: "Open energy saving settings" }
        }
    }

    Section {
        visible: page.hasBrightness
        title: "Brightness"
        Row {
            width: parent.width
            spacing: 12
            Slider { width: parent.width - 52; value: page.brightness; onMoved: v => page.setBrightness(v) }
            Value { width: 40; horizontalAlignment: Text.AlignRight; text: Math.round(page.brightness * 100) + "%" }
        }
    }

    Section {
        visible: page.hasBattery
        title: "Battery"
        Row {
            spacing: 14
            Value { text: Math.round(page.bat.percentage * 100) + "%"; font.pixelSize: Style.title; color: Style.level(1 - page.bat.percentage) }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Label {
                    color: page.charging ? Style.accent : Style.dim
                    text: page.charging ? "Charging · full in " + Style.duration(page.bat.timeToFull)
                        : page.bat.state === UPowerDeviceState.Discharging ? "On battery · " + Style.duration(page.bat.timeToEmpty) + " left"
                        : page.bat.state === UPowerDeviceState.FullyCharged ? "Fully charged" : "Plugged in"
                }
                Label { text: Math.abs(page.bat.changeRate).toFixed(1) + " W" }
            }
        }
        Bar { width: parent.width; value: page.bat.percentage; color: Style.level(1 - page.bat.percentage) }
        Grid {
            id: details
            columns: 4
            width: parent.width
            rowSpacing: 10
            readonly property var i: SysMon.info
            // Batteries report charge (µAh) or energy (µWh), never NaN either way.
            readonly property bool byCharge: !!i.bat_charge_full
            readonly property real full: Number(byCharge ? i.bat_charge_full : i.bat_energy_full)
            readonly property real design: Number(byCharge ? i.bat_charge_full_design : i.bat_energy_full_design)
            Repeater {
                model: [
                    { name: "Health", value: details.design ? Math.min(100, Math.round(details.full / details.design * 100)) + "%" : "—" },
                    { name: "Cycles", value: details.i.bat_cycle_count ?? "—" },
                    { name: "Charge limit", value: details.i.bat_charge_control_end_threshold ? details.i.bat_charge_control_end_threshold + "%" : "—" },
                    { name: "Capacity", value: !details.design ? "—" : details.byCharge ? (details.full / 1000).toFixed(0) + " / " + (details.design / 1000).toFixed(0) + " mAh"
                        : (details.full / 1e6).toFixed(1) + " / " + (details.design / 1e6).toFixed(1) + " Wh" },
                    { name: "Voltage", value: SysMon.bat.volts.toFixed(2) + " V" },
                    { name: "Current", value: SysMon.bat.amps.toFixed(2) + " A" },
                    { name: "Cell", value: (details.i.bat_manufacturer ?? "") + " " + (details.i.bat_model_name ?? "") },
                    { name: "Technology", value: details.i.bat_technology ?? "—" }
                ]
                Stat { required property var modelData; width: details.width / 4; name: modelData.name; value: modelData.value }
            }
        }
    }

    Row {
        visible: page.hasBattery
        width: parent.width
        spacing: 10
        GraphBlock {
            width: (parent.width - 10) / 2
            name: "Battery · 24 h"
            value: BatteryHistory.values.length ? Math.round(Math.min(...BatteryHistory.values)) + "–" + Math.round(Math.max(...BatteryHistory.values)) + "%" : "No history yet"
            graphHeight: 64; count: BatteryHistory.slots; values: BatteryHistory.values; max: 100; format: v => Math.round(v) + "%"
        }
        GraphBlock {
            width: (parent.width - 10) / 2
            name: "Power draw"
            value: SysMon.bat.watts.toFixed(1) + " W"
            tip: "Show processes"
            onClicked: { Menu.tab = "processes"; Menu.page = "system" }
            graphHeight: 64; values: SysMon.recent(SysMon.powerHist); format: v => v.toFixed(1) + " W"
        }
    }

    Section {
        title: "Power profile"
        Tabs {
            model: [{ id: String(PowerProfile.PowerSaver), label: "Power saver" }, { id: String(PowerProfile.Balanced), label: "Balanced" }]
                .concat(PowerProfiles.hasPerformanceProfile ? [{ id: String(PowerProfile.Performance), label: "Performance" }] : [])
            current: String(PowerProfiles.profile)
            onCurrentChanged: if (PowerProfiles.profile !== Number(current)) PowerProfiles.profile = Number(current)
        }
    }
}
