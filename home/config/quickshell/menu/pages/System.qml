import QtQuick
import QtQuick.Controls.Basic as C
import qs
import qs.components
import qs.services

Item {
    id: page
    readonly property var rate: v => Style.bytes(v) + "/s"
    readonly property var pct: v => Math.round(v) + "%"
    readonly property var deg: v => Math.round(v) + "°"
    function peak(a) { return a.length ? Math.max(...a) : 0 }
    // Text stays white until a load / temperature gets high; graphs and bars always use Style.level.
    function hot(v) { return v > 0.75 ? Style.level(v) : Style.fg }
    function btop() { Menu.run(["ghostty", "-e", "btop"]) }

    component Meter: Clickable {
        property string name
        property real value
        property string text
        property color barColor: Style.level(value)
        enabled: tip !== ""
        opacity: 1
        implicitHeight: 26
        radius: 6
        Label { x: 6; width: 110; text: parent.name; anchors.verticalCenter: parent.verticalCenter }
        Bar { x: 122; width: parent.width - 122 - 200; anchors.verticalCenter: parent.verticalCenter; value: parent.value; color: parent.barColor }
        Value { anchors.right: parent.right; anchors.rightMargin: 6; width: 180; horizontalAlignment: Text.AlignRight; text: parent.text; anchors.verticalCenter: parent.verticalCenter }
    }

    Row {
        id: header
        width: parent.width
        Title { width: parent.width - range.width; text: "System"; anchors.verticalCenter: parent.verticalCenter }
        Tabs {
            id: range
            model: [{ id: "30", label: "1 min" }, { id: "150", label: "5 min" }, { id: "450", label: "15 min" }]
            current: String(SysMon.range)
            onCurrentChanged: SysMon.range = Number(current)
        }
    }
    Binding { target: SysMon; property: "detailTab"; value: tabs.current }
    Tabs {
        id: tabs
        y: header.height + 10
        fromMenu: true
        model: [
            { id: "overview", label: "Overview" }, { id: "cpu", label: "CPU" }, { id: "memory", label: "Memory" },
            { id: "sensors", label: "Sensors" }, { id: "disk", label: "Disk" },
            { id: "network", label: "Network" }, { id: "processes", label: "Processes" }
        ]
    }

    Item {
        id: body
        y: tabs.y + tabs.height + 14
        width: parent.width
        height: parent.height - y

        // Overview
        Column {
            visible: tabs.current === "overview"
            width: parent.width
            spacing: 14
            Row {
                width: parent.width
                Stat { width: parent.width / 6; name: "Host"; value: SysMon.info.host ?? ""; tip: "Open Info Center"; onClicked: Menu.run(["kinfocenter"]) }
                Stat {
                    width: parent.width / 6; name: "NixOS"; value: (SysMon.info.nixos ?? "").split(".").slice(0, 2).join("."); tip: (SysMon.info.nixos ?? "") + " · show generations"
                    onClicked: { Menu.tab = "system"; Menu.page = "nix" }
                }
                Stat { width: parent.width / 6; name: "Kernel"; value: SysMon.info.kernel ?? ""; tip: "Open Info Center"; onClicked: Menu.run(["kinfocenter"]) }
                Stat { width: parent.width / 6; name: "Uptime"; value: Style.duration(SysMon.uptime) }
                Stat { width: parent.width / 6; name: "Load 1 / 5 / 15"; value: SysMon.load.map(l => l.toFixed(2)).join("  ") }
                Stat { width: parent.width / 6; name: "Processes"; value: SysMon.procCount; tip: "Show processes"; onClicked: tabs.current = "processes" }
            }
            Grid {
                columns: 2
                spacing: 10
                width: parent.width
                GraphBlock {
                    width: (parent.width - 10) / 2; tip: "Show CPU details"; onClicked: tabs.current = "cpu"
                    name: "CPU"; value: page.pct(SysMon.cpu * 100); valueColor: page.hot(SysMon.cpu); lineColor: Style.level(SysMon.cpu)
                    values: SysMon.recent(SysMon.cpuHist).map(v => v * 100); max: 100; format: page.pct
                }
                GraphBlock {
                    readonly property real used: SysMon.memUsed / SysMon.memTotal
                    width: (parent.width - 10) / 2; tip: "Show memory details"; onClicked: tabs.current = "memory"
                    name: "Memory"; value: Style.bytes(SysMon.memUsed) + " / " + Style.bytes(SysMon.memTotal); valueColor: page.hot(used); lineColor: Style.level(used)
                    values: SysMon.recent(SysMon.memHist).map(v => v * 100); max: 100; format: page.pct
                }
                GraphBlock {
                    width: (parent.width - 10) / 2; tip: "Show network details"; onClicked: tabs.current = "network"
                    name: "Network"; legend: ["Down", "Up"]; value: page.rate(SysMon.rxRate) + "  " + page.rate(SysMon.txRate)
                    values: SysMon.recent(SysMon.rxHist); values2: SysMon.recent(SysMon.txHist); format: page.rate
                }
                GraphBlock {
                    width: (parent.width - 10) / 2; tip: "Show sensors"; onClicked: tabs.current = "sensors"
                    name: "CPU temperature"; value: Math.round(SysMon.temp) + "°C"; valueColor: page.hot(SysMon.temp / 100); lineColor: Style.level(SysMon.temp / 100)
                    values: SysMon.recent(SysMon.tempHist); format: page.deg
                }
            }
        }

        // CPU
        Column {
            id: cpuTab
            visible: tabs.current === "cpu"
            width: parent.width
            spacing: 14
            readonly property var mhz: SysMon.cores.map(c => c.mhz)
            Row {
                width: parent.width
                Stat { width: parent.width / 2; name: "Model"; value: SysMon.info.cpuModel ?? "" }
                Stat { width: parent.width / 6; name: "Governor"; value: SysMon.info.governor ?? "" }
                Stat { width: parent.width / 6; name: "Profile (EPP)"; value: (SysMon.info.epp ?? "").replace(/_/g, " ") }
                Stat {
                    width: parent.width / 6; name: "Avg / max GHz"
                    value: (cpuTab.mhz.reduce((a, b) => a + b, 0) / Math.max(1, SysMon.cores.length) / 1000).toFixed(1)
                        + " / " + ((SysMon.info.cpuMaxMhz ?? 0) / 1000).toFixed(1)
                }
            }
            GraphBlock {
                width: parent.width
                name: "Total load · " + SysMon.cores.length + " cores"; value: page.pct(SysMon.cpu * 100); valueColor: page.hot(SysMon.cpu); lineColor: Style.level(SysMon.cpu)
                values: SysMon.recent(SysMon.cpuHist).map(v => v * 100); max: 100; format: page.pct; graphHeight: 100
            }
            Grid {
                x: 6
                columns: 4
                columnSpacing: 16
                rowSpacing: 10
                width: parent.width - 12
                Repeater {
                    model: SysMon.cores
                    Column {
                        id: core
                        required property var modelData
                        required property int index
                        width: (parent.width - 48) / 4
                        spacing: 4
                        Item {
                            width: parent.width; height: coreVal.height
                            Label { text: "C" + core.index; font.pixelSize: Style.tiny }
                            Value { id: coreVal; anchors.right: parent.right; font.pixelSize: Style.tiny; color: page.hot(core.modelData.load)
                                text: page.pct(core.modelData.load * 100) + " · " + (core.modelData.mhz / 1000).toFixed(1) + " GHz" }
                        }
                        Bar { width: parent.width; value: core.modelData.load; color: Style.level(core.modelData.load) }
                    }
                }
            }
        }

        // Memory
        Column {
            id: memTab
            visible: tabs.current === "memory"
            width: parent.width
            spacing: 14
            readonly property var m: SysMon.mem
            readonly property real total: m.MemTotal ?? 1
            readonly property real cache: (m.Cached ?? 0) + (m.SReclaimable ?? 0)
            readonly property real swapUsed: (m.SwapTotal ?? 0) - (m.SwapFree ?? 0)
            Column {
                width: parent.width
                Meter { width: parent.width; name: "Used"; value: SysMon.memUsed / memTab.total; text: Style.bytes(SysMon.memUsed) + " / " + Style.bytes(memTab.total) }
                Meter { width: parent.width; name: "Cache"; barColor: Style.dim; value: memTab.cache / memTab.total; text: Style.bytes(memTab.cache) }
                Meter { width: parent.width; name: "Buffers"; barColor: Style.dim; value: (memTab.m.Buffers ?? 0) / memTab.total; text: Style.bytes(memTab.m.Buffers ?? 0) }
                Meter { width: parent.width; name: "Shared"; barColor: Style.dim; value: (memTab.m.Shmem ?? 0) / memTab.total; text: Style.bytes(memTab.m.Shmem ?? 0) }
                Meter { width: parent.width; name: "Free"; barColor: Style.dim; value: (memTab.m.MemFree ?? 0) / memTab.total; text: Style.bytes(memTab.m.MemFree ?? 0) }
                Meter {
                    width: parent.width; name: "Swap"
                    value: memTab.swapUsed / Math.max(1, memTab.m.SwapTotal ?? 0)
                    text: (memTab.m.SwapTotal ?? 0) ? Style.bytes(memTab.swapUsed) + " / " + Style.bytes(memTab.m.SwapTotal) : "None"
                }
            }
            GraphBlock {
                readonly property real used: SysMon.memUsed / SysMon.memTotal
                width: parent.width
                name: "Memory used"; value: page.pct(used * 100); valueColor: page.hot(used); lineColor: Style.level(used)
                values: SysMon.recent(SysMon.memHist).map(v => v * 100); max: 100; format: page.pct; graphHeight: 110
            }
        }

        // Sensors
        Column {
            id: sensTab
            visible: tabs.current === "sensors"
            width: parent.width
            spacing: 14
            readonly property var cores: SysMon.temps.filter(t => t.chip === "coretemp" && t.label.startsWith("Core"))
                .sort((a, b) => Number(a.label.slice(5)) - Number(b.label.slice(5)))
            function find(chip, label) { return SysMon.temps.find(t => t.chip === chip && (!label || t.label.startsWith(label)))?.c }
            GraphBlock {
                width: parent.width
                name: "CPU package"; value: Math.round(SysMon.temp) + "°C"; valueColor: page.hot(SysMon.temp / 100); lineColor: Style.level(SysMon.temp / 100)
                values: SysMon.recent(SysMon.tempHist); format: page.deg; graphHeight: 60
            }
            GraphBlock {
                visible: (SysMon.info.gpuMaxMhz ?? 0) > 0
                width: parent.width
                name: "GPU"; value: SysMon.gpuMhz + " / " + (SysMon.info.gpuMaxMhz ?? 0) + " MHz"
                values: SysMon.recent(SysMon.gpuHist); max: SysMon.info.gpuMaxMhz ?? 0; format: v => Math.round(v) + " MHz"; graphHeight: 60
            }
            // Only the sensors this machine has.
            Grid {
                columns: 5
                width: parent.width
                rowSpacing: 4
                Repeater {
                    model: [
                        ["Cores max", sensTab.cores.length ? Math.max(...sensTab.cores.map(t => t.c)) : undefined],
                        ["Cores avg", sensTab.cores.length ? sensTab.cores.reduce((a, t) => a + t.c, 0) / sensTab.cores.length : undefined],
                        ["SSD", sensTab.find("nvme", "Composite")],
                        ["RAM", sensTab.find("spd5118")],
                        ["Wi-Fi", sensTab.find("iwlwifi_1")],
                        ["Battery", sensTab.find("cros_ec", "battery")],
                        ["EC CPU", sensTab.find("cros_ec", "cpu")],
                        ["EC DDR", sensTab.find("cros_ec", "ddr")],
                        ["EC board", sensTab.find("cros_ec", "local")]
                    ].filter(s => s[1] !== undefined)
                    Stat {
                        required property var modelData
                        width: sensTab.width / 5
                        name: modelData[0]; value: Math.round(modelData[1]) + "°C"; valueColor: page.hot(modelData[1] / 100)
                    }
                }
                Stat { visible: SysMon.fan > 0; width: sensTab.width / 5; name: "Fan"; value: Math.round(SysMon.fan) + " RPM" }
            }
            Section {
                visible: sensTab.cores.length > 0
                title: "Per core"
                Grid {
                    x: 6
                    columns: 8
                    width: parent.width - 12
                    rowSpacing: 6
                    Repeater {
                        model: sensTab.cores
                        Value {
                            required property var modelData
                            width: (sensTab.width - 12) / 8
                            font.pixelSize: Style.small
                            color: page.hot(modelData.c / 100)
                            text: modelData.label.replace("Core ", "C") + " " + Math.round(modelData.c) + "°"
                        }
                    }
                }
            }
        }

        // Disk
        Column {
            visible: tabs.current === "disk"
            width: parent.width
            spacing: 14
            Row {
                width: parent.width
                Stat { width: parent.width / 4; name: "Drive"; value: SysMon.info.diskModel ?? "—" }
                Stat { width: parent.width / 4; name: "Read / write"; value: page.rate(SysMon.readRate) + "  " + page.rate(SysMon.writeRate) }
                Stat { width: parent.width / 4; name: "Read since boot"; value: Style.bytes(SysMon.readTotal) }
                Stat { width: parent.width / 4; name: "Written since boot"; value: Style.bytes(SysMon.writeTotal) }
            }
            GraphBlock {
                width: parent.width
                name: "Throughput"; legend: ["Read", "Write"]
                value: "Peak " + page.rate(page.peak(SysMon.recent(SysMon.readHist).concat(SysMon.recent(SysMon.writeHist))))
                values: SysMon.recent(SysMon.readHist); values2: SysMon.recent(SysMon.writeHist); format: page.rate; graphHeight: 100
            }
            Section {
                title: "Mounts"
                Column {
                    width: parent.width
                    Repeater {
                        model: SysMon.mounts
                        Meter {
                            required property var modelData
                            width: parent.width
                            name: modelData.target
                            value: modelData.used / modelData.size
                            text: Style.bytes(modelData.used) + " / " + Style.bytes(modelData.size) + " · " + modelData.fstype
                            tip: "Open in Dolphin"
                            onClicked: Menu.run(["dolphin", modelData.target])
                        }
                    }
                }
            }
        }

        // Network
        Item {
            visible: tabs.current === "network"
            anchors.fill: parent
            IpStatus { id: pub }
            ListView {
                y: pub.height + 18
                width: parent.width
                height: parent.height - y
                clip: true
                spacing: 18
                model: SysMon.links
                C.ScrollBar.vertical: Scroller {}
                delegate: Section {
                    id: link
                    required property var modelData
                    required property int index
                    readonly property var r: SysMon.ifaces[modelData.name] ?? { rx: 0, tx: 0, rxTotal: 0, txTotal: 0 }
                    readonly property var h: SysMon.ifaceHist[modelData.name] ?? { rx: [], tx: [] }
                    readonly property var addrs: modelData.ips.map(a => a.split("/")[0])
                    width: ListView.view.width - 14
                    divider: index > 0
                    Item {
                        x: 6; width: parent.width - 12; height: linkName.height
                        Value { id: linkName; width: parent.width - linkState.width - 10; text: link.modelData.name + (link.modelData.wifi ? " · " + link.modelData.wifi.ssid : ""); font.weight: Font.DemiBold }
                        Label { id: linkState; anchors.right: parent.right; text: link.modelData.state.toLowerCase(); color: link.modelData.state === "UP" ? Style.ok : Style.dim }
                    }
                    Row {
                        width: parent.width
                        Stat {
                            width: parent.width / 2; name: "Addresses"; value: link.modelData.ips.join("   ") || "—"
                            tip: link.addrs.length ? "Copy " + link.addrs.join(" ") : ""; onClicked: Menu.copy(link.addrs.join(" "))
                        }
                        Stat { width: parent.width / 4; name: "MAC"; value: link.modelData.mac ?? "—"; tip: link.modelData.mac ? "Copy MAC address" : ""; onClicked: Menu.copy(link.modelData.mac) }
                        Stat { width: parent.width / 4; name: link.modelData.wifi ? "Link · signal" : "Link"; value: link.modelData.wifi ? link.modelData.wifi.rate + " · " + link.modelData.wifi.signal + "%" : "—" }
                    }
                    Row {
                        width: parent.width
                        Stat { width: parent.width / 4; name: "↓ now / peak"; value: page.rate(link.r.rx) + " / " + page.rate(page.peak(SysMon.recent(link.h.rx))) }
                        Stat { width: parent.width / 4; name: "↑ now / peak"; value: page.rate(link.r.tx) + " / " + page.rate(page.peak(SysMon.recent(link.h.tx))) }
                        Stat { width: parent.width / 4; name: "↓ since boot"; value: Style.bytes(link.r.rxTotal) }
                        Stat { width: parent.width / 4; name: "↑ since boot"; value: Style.bytes(link.r.txTotal) }
                    }
                    GraphBlock {
                        width: parent.width
                        name: "Traffic"; legend: ["Down", "Up"]; value: page.rate(link.r.rx) + "  " + page.rate(link.r.tx)
                        values: SysMon.recent(link.h.rx); values2: SysMon.recent(link.h.tx); format: page.rate; graphHeight: 70
                    }
                }
            }
        }

        // Processes
        Column {
            visible: tabs.current === "processes"
            width: parent.width
            spacing: 10
            Item {
                width: parent.width; height: btopPill.height
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: SysMon.procs.length ? SysMon.procCount + " processes, sampled every 3 s" : "Loading…"
                }
                Pill { id: btopPill; anchors.right: parent.right; label: "Open btop"; onClicked: page.btop() }
            }
            Row {
                width: parent.width
                spacing: 16
                Repeater {
                    model: [
                        { name: "Top CPU", list: SysMon.procs.filter(p => p.name !== "top").sort((a, b) => b.cpu - a.cpu).slice(0, 14), value: p => p.cpu.toFixed(1) + "%" },
                        { name: "Top memory", list: SysMon.procs.slice().sort((a, b) => b.rss - a.rss).slice(0, 14), value: p => Style.bytes(p.rss) }
                    ]
                    Section {
                        id: plist
                        required property var modelData
                        width: (body.width - 16) / 2
                        title: modelData.name
                        Column {
                            width: parent.width
                            Repeater {
                                model: plist.modelData.list
                                Clickable {
                                    id: proc
                                    required property var modelData
                                    width: parent.width; height: 22; radius: 6
                                    focusable: false // the Open btop pill is the keyboard path
                                    tip: "Open btop"
                                    onClicked: page.btop()
                                    Label { x: 6; width: 56; text: proc.modelData.pid; font.pixelSize: Style.tiny; anchors.verticalCenter: parent.verticalCenter }
                                    Value {
                                        x: 62; width: parent.width - 62 - 86; anchors.verticalCenter: parent.verticalCenter
                                        text: proc.modelData.name.replace(/^\./, "").replace(/-w(r(a(p(p(ed?)?)?)?)?)?$/, ""); font.pixelSize: Style.small
                                    }
                                    Value {
                                        anchors.right: parent.right; anchors.rightMargin: 6; width: 80; anchors.verticalCenter: parent.verticalCenter
                                        horizontalAlignment: Text.AlignRight; text: plist.modelData.value(proc.modelData); font.pixelSize: Style.small
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
