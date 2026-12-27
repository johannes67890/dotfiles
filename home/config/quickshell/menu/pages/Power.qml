import QtQuick
import QtQuick.Controls.Basic as C
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs
import qs.components
import qs.services
import "../services/history.js" as History

Flickable {
    id: page
    contentHeight: content.height
    boundsBehavior: Flickable.StopAtBounds
    clip: true
    C.ScrollBar.vertical: Scroller {}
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

    Column {
        id: content
        width: page.width - 14
        spacing: 18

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

        Row {
            width: parent.width
            spacing: 24
            Section {
                visible: page.hasBrightness
                width: parent.width - profile.width - 24
                title: "Brightness"
                Row {
                    width: parent.width
                    height: 32
                    spacing: 12
                    Slider { width: parent.width - 52; anchors.verticalCenter: parent.verticalCenter; value: page.brightness; onMoved: v => page.setBrightness(v) }
                    Value { width: 40; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight; text: Math.round(page.brightness * 100) + "%" }
                }
            }
            Section {
                id: profile
                width: profiles.width
                title: "Power profile"
                Tabs {
                    id: profiles
                    model: [{ id: String(PowerProfile.PowerSaver), label: "Power saver" }, { id: String(PowerProfile.Balanced), label: "Balanced" }]
                        .concat(PowerProfiles.hasPerformanceProfile ? [{ id: String(PowerProfile.Performance), label: "Performance" }] : [])
                    current: String(PowerProfiles.profile)
                    onCurrentChanged: if (PowerProfiles.profile !== Number(current)) PowerProfiles.profile = Number(current)
                }
            }
        }

        Section {
            id: battery
            visible: page.hasBattery
            title: "Battery"
            readonly property int days: Number(range.current)
            readonly property var readings: BatteryHistory.readings
            readonly property real now: { readings; return Date.now() / 1000 } // moves on with each refresh
            readonly property var perDay: days > 1 ? History.perDay(readings, days, now) : []
            // 1 day is the last 24 h; 7 and 30 days are calendar days, today included.
            readonly property var total: History.drain(readings, perDay.length ? perDay[0].t : now - 86400, now)
            readonly property bool partial: perDay.length > 0 && readings.length > 0 && readings[0][0] > perDay[0].t + 86400
            Item {
                width: parent.width; height: 34
                Row {
                    spacing: 14
                    anchors.verticalCenter: parent.verticalCenter
                    Value { text: Math.round(page.bat.percentage * 100) + "%"; font.pixelSize: Style.title; color: Style.charge(page.bat.percentage) }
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
                Tabs {
                    id: range
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    model: [{ id: "1", label: "1 day" }, { id: "7", label: "7 days" }, { id: "30", label: "30 days" }]
                }
            }
            GraphBlock {
                visible: battery.days === 1
                width: parent.width
                name: "Charge"
                graphHeight: 120; span: 86400; gap: History.BREAK
                points: battery.readings.filter(r => r[0] > battery.now - 86400).map(r => ({ t: r[0], v: r[1] })).concat([{ t: battery.now, v: page.bat.percentage * 100 }])
                max: 100; bands: Style.chargeBands; guides: [20, 50]; format: v => Math.round(v) + "%"
            }
            DayBars {
                visible: battery.days > 1
                width: parent.width
                days: battery.perDay
                average: battery.total.life ?? 0
                value: battery.partial ? "First reading " + Qt.formatDate(new Date(battery.readings[0][0] * 1000), "d MMM") : ""
            }
            Row {
                width: parent.width
                Stat { width: parent.width / 3; name: "A full charge lasts"; value: battery.total.life ? Style.duration(battery.total.life) : "Too little use to tell" }
                Stat { width: parent.width / 3; name: "Time on battery"; value: (battery.total.seconds / 3600).toFixed(1) + " h" }
                Stat { width: parent.width / 3; name: "Battery used"; value: Math.round(battery.total.used) + "%" }
            }
        }

        GraphBlock {
            visible: page.hasBattery
            width: parent.width
            name: "Power draw"
            value: SysMon.bat.watts.toFixed(1) + " W"
            tip: "Show processes"
            // The last stop for Tab / j k: scroll the details below it into view, and back up when leaving.
            onActiveFocusChanged: page.contentY = activeFocus ? Math.max(0, page.contentHeight - page.height) : 0
            onClicked: { Menu.tab = "processes"; Menu.page = "system" }
            graphHeight: 64; points: SysMon.points("watts"); format: v => v.toFixed(1) + " W"
        }

        Section {
            visible: page.hasBattery
            title: "Battery details"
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
    }
}
