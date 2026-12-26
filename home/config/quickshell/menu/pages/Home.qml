import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.UPower
import Quickshell.Widgets
import qs
import qs.components
import qs.services

Item {
    id: home
    focus: true
    // The search fills the page while focused (or while it holds text); otherwise the dashboard shows.
    readonly property bool searching: search.field.activeFocus || search.text !== ""
    readonly property var player: Media.player
    Component.onCompleted: { Dnd.refresh(); Mail.refresh(); useSearch() }
    function useSearch() { if (Menu.search) { search.text = Menu.search; search.field.forceActiveFocus(); Menu.search = "" } }
    // Start searching from anywhere on Home: shell.qml sends printable keys here ("/" only focuses).
    function typeToSearch(ch) { search.field.forceActiveFocus(); if (ch !== "/") search.field.insert(search.field.cursorPosition, ch) }
    // Esc in an empty search box goes back to the dashboard instead of closing the menu.
    function back() { if (!search.field.activeFocus) return false; home.forceActiveFocus(); return true }
    Connections { target: Menu; function onSearchChanged() { home.useSearch() } }

    // Pages the search can jump to, besides apps.
    readonly property var pageHits: [
        { id: "system", label: "System", words: "system cpu memory ram temperature sensors fan disk network processes top battery gpu" },
        { id: "media", label: "Media", words: "music spotify player song" },
        { id: "audio", label: "Audio", words: "sound volume mute speaker" },
        { id: "network", label: "Network", words: "wifi wi-fi internet vpn proton ip" },
        { id: "bluetooth", label: "Bluetooth", words: "bluetooth headphones devices pair" },
        { id: "power", label: "Power & display", words: "battery brightness power profile screen" },
        { id: "activity", label: "Mail", words: "mail email inbox thunderbird unread activity notifications" },
        { id: "docker", label: "Docker", words: "docker containers" },
        { id: "nix", label: "NixOS", words: "nix nixos garbage generation flake packages nixpkgs options install update" },
        { id: "session", label: "Session", words: "lock sleep suspend logout reboot restart shutdown power off" }
    ].filter(p => Menu.known(p.id))
    readonly property string query: search.text.trim()
    readonly property var results: {
        const q = query.toLowerCase()
        if (!q) return []
        const has = s => (s ?? "").toLowerCase().includes(q)
        const apps = DesktopEntries.applications.values
            .filter(e => !e.noDisplay && (has(e.name) || has(e.genericName) || (e.keywords ?? []).some(has)))
            .sort((a, b) => (b.name.toLowerCase().startsWith(q) ? 1 : 0) - (a.name.toLowerCase().startsWith(q) ? 1 : 0))
            .slice(0, 6)
            .map(e => ({ kind: "app", label: e.name, detail: e.genericName || e.comment, entry: e }))
        const pages = pageHits.filter(p => has(p.label) || p.words.includes(q))
            .map(p => ({ kind: "page", label: p.label, detail: "Menu page", id: p.id }))
        const calc = Calc.result && Calc.input === query
            ? [{ kind: "calc", label: "= " + Calc.result, detail: "Calculator · Enter copies" }] : []
        // The calculator answers asynchronously, so it goes after the instant hits instead of shifting them.
        return apps.concat(pages, calc, [{ kind: "web", label: "Search Brave for \"" + query + "\"", detail: "Web" }])
    }
    onQueryChanged: Calc.query(query)

    function activate(r) {
        if (!r) return
        if (r.kind === "app") { Menu.showing = false; r.entry.execute() }
        else if (r.kind === "calc") { Calc.copy(); Menu.showing = false }
        else if (r.kind === "page") { Menu.page = r.id }
        else Menu.run(["xdg-open", "https://search.brave.com/search?q=" + encodeURIComponent(query)])
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    // ── glance header: search + weather on the left, the clock on the right ──
    SearchBox {
        id: search
        width: home.searching ? parent.width : 300
        placeholder: home.searching ? "Apps, pages or the web" : "Search"
        status: home.searching ? "" : "Type anywhere"
        Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        onMoved: delta => delta > 0 ? resultList.incrementCurrentIndex() : resultList.decrementCurrentIndex()
        onAccepted: home.activate(home.results[resultList.currentIndex])
    }

    Item {
        visible: !home.searching
        width: parent.width
        height: parent.height

        Title {
            id: clockText
            anchors.right: parent.right; anchors.rightMargin: 8
            y: -12
            text: Qt.formatTime(clock.date, "HH:mm")
            font.pixelSize: 60
        }
        Clickable {
            id: dateBtn
            anchors.right: parent.right; anchors.top: clockText.bottom; anchors.topMargin: -6
            width: dateText.implicitWidth + 16; height: 26; radius: 6
            tip: "Open calendar"
            onClicked: Menu.run(["thunderbird", "-calendar"])
            Value { id: dateText; anchors.centerIn: parent; text: Qt.formatDate(clock.date, "dddd d MMMM"); color: Style.dim }
        }
        // weather: click opens DMI's forecast, or retries after an error
        Clickable {
            id: weather
            y: 54
            width: weatherRow.implicitWidth + 20; height: 56; radius: 10
            tip: Weather.error ? "Try again" : "Open DMI forecast"
            onClicked: Weather.error ? Weather.refresh() : Menu.run(["xdg-open", "https://www.dmi.dk/lokation/show/DK/2618425/K%C3%B8benhavn/"])
            Row {
                id: weatherRow
                x: 10; anchors.verticalCenter: parent.verticalCenter
                spacing: 10
                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    code: Weather.error ? 0xF0450 : Weather.glyph(Weather.code)
                    color: Weather.error ? Style.bad : Style.fg
                    font.pixelSize: 34
                }
                Title {
                    visible: Weather.ready && !Weather.error
                    anchors.verticalCenter: parent.verticalCenter
                    text: Math.round(Weather.temp) + "°"
                    color: Style.accent
                    font.pixelSize: 32
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    Value {
                        text: Weather.error || (Weather.ready ? Weather.describe(Weather.code) : "Loading weather…")
                        color: Weather.error ? Style.bad : Style.fg
                    }
                    Label { text: Weather.error ? "Click to try again" : "Copenhagen" }
                }
            }
        }
        Row {
            visible: Weather.ready && !Weather.error
            anchors.left: weather.right; anchors.leftMargin: 18
            anchors.verticalCenter: weather.verticalCenter
            spacing: 4
            Repeater {
                model: Weather.hours.slice(0, 5)
                Column {
                    required property var modelData
                    width: 36
                    spacing: 2
                    Label { anchors.horizontalCenter: parent.horizontalCenter; text: parent.modelData.time; font.pixelSize: Style.tiny }
                    Icon { anchors.horizontalCenter: parent.horizontalCenter; code: Weather.glyph(parent.modelData.code); font.pixelSize: 13; color: Style.dim }
                    Label { anchors.horizontalCenter: parent.horizontalCenter; text: Math.round(parent.modelData.temp) + "°" }
                }
            }
        }

        // quick toggles and screenshots as icons; the hovered (or focused) one is named next to them
        Row {
            id: toggles
            y: 128
            spacing: 6
            property string hint: "" // id of the button being pointed at
            readonly property var bt: Bluetooth.defaultAdapter
            readonly property var groups: [[
                { id: "wifi", tip: Networking.wifiEnabled ? "Wi-Fi on" : "Wi-Fi off", code: Networking.wifiEnabled ? 0xF05A9 : 0xF05AA,
                  on: Networking.wifiEnabled, act: () => Networking.wifiEnabled = !Networking.wifiEnabled }
            ].concat(toggles.bt ? [
                { id: "bt", tip: toggles.bt.enabled ? "Bluetooth on" : "Bluetooth off", code: toggles.bt.enabled ? 0xF00AF : 0xF00B2,
                  on: toggles.bt.enabled, act: () => toggles.bt.enabled = !toggles.bt.enabled }
            ] : [], [
                { id: "dnd", tip: Dnd.on ? "Do not disturb on" : "Do not disturb off", code: Dnd.on ? 0xF009B : 0xF009A,
                  on: Dnd.on, act: () => Dnd.set(!Dnd.on) },
                { id: "vpn", tip: Vpn.name ? "VPN on · " + Vpn.name : "Not protected · open Network", code: Vpn.name ? 0xF0582 : 0xF099E,
                  on: !!Vpn.name, bad: !!Vpn.publicIp && !Vpn.name, act: () => Menu.page = "network" }
            ]), [
                { id: "saver", tip: "Power saver", code: 0xF032A, on: PowerProfiles.profile === PowerProfile.PowerSaver,
                  act: () => PowerProfiles.profile = PowerProfile.PowerSaver },
                { id: "balanced", tip: "Balanced", code: 0xF05D1, on: PowerProfiles.profile === PowerProfile.Balanced,
                  act: () => PowerProfiles.profile = PowerProfile.Balanced }
            ].concat(PowerProfiles.hasPerformanceProfile ? [
                { id: "performance", tip: "Performance", code: 0xF04C5, on: PowerProfiles.profile === PowerProfile.Performance,
                  act: () => PowerProfiles.profile = PowerProfile.Performance }
            ] : []), [
                { id: "region", tip: "Screenshot a region", code: 0xF0A6D, act: () => Menu.run(["spectacle", "-r"]) },
                { id: "window", tip: "Screenshot the active window", code: 0xF0614, act: () => Menu.run(["spectacle", "-a"]) },
                { id: "full", tip: "Screenshot the full screen", code: 0xF0E51, act: () => Menu.run(["spectacle", "-f"]) }
            ]]

            Repeater {
                model: toggles.groups
                Row {
                    id: group
                    required property var modelData
                    required property int index
                    spacing: 6
                    Rectangle { visible: group.index > 0; width: 1; height: 24; color: Style.line; anchors.verticalCenter: parent.verticalCenter }
                    Repeater {
                        model: group.modelData
                        Clickable {
                            id: btn
                            required property var modelData
                            width: 36; height: 36; radius: 10
                            active: modelData.on ?? false
                            onClicked: modelData.act()
                            onHoveredChanged: toggles.hint = hovered ? modelData.id : ""
                            onActiveFocusChanged: toggles.hint = activeFocus ? modelData.id : ""
                            Icon {
                                anchors.centerIn: parent
                                code: btn.modelData.code
                                color: btn.modelData.bad ? Style.bad : btn.active ? Style.accent : Style.fg
                                font.pixelSize: 15
                            }
                        }
                    }
                }
            }
            Label {
                leftPadding: 8
                anchors.verticalCenter: parent.verticalCenter
                // looked up by id, so it shows the new state right after a click
                text: [].concat(...toggles.groups).find(t => t.id === toggles.hint)?.tip ?? ""
            }
        }

        // ── quiet rows: system | VPN, mail, battery ──
        Rectangle { id: divider; y: 182; width: parent.width; height: 1; color: Style.line }
        Row {
            id: columns
            y: divider.y + 16
            width: parent.width
            spacing: 32
            readonly property real side: (width - spacing) / 2

            Section {
                width: columns.side
                title: "System"
                Column {
                    width: parent.width
                    spacing: 2
                    Repeater {
                        model: [
                            { name: "CPU", tab: "cpu", value: SysMon.cpu, text: Math.round(SysMon.cpu * 100) + "%" },
                            { name: "Memory", tab: "memory", value: SysMon.memUsed / SysMon.memTotal, text: Style.bytes(SysMon.memUsed) + " of " + Style.bytes(SysMon.memTotal) },
                            { name: "Temperature", tab: "sensors", value: SysMon.temp / 100, text: Math.round(SysMon.temp) + " °C" },
                            { name: "Disk", tab: "disk", value: SysMon.diskUsed / SysMon.diskTotal, text: Style.bytes(SysMon.diskUsed) + " of " + Style.bytes(SysMon.diskTotal) },
                            { name: "Network", tab: "network", value: -1, text: "↓ " + Style.bytes(SysMon.rxRate) + "/s · ↑ " + Style.bytes(SysMon.txRate) + "/s" }
                        ]
                        Clickable {
                            id: stat
                            required property var modelData
                            width: parent.width; height: 36; radius: 8
                            tip: "Show " + modelData.name.toLowerCase() + " details"
                            onClicked: { Menu.tab = modelData.tab; Menu.page = "system" }
                            Label { x: 10; y: 6; text: stat.modelData.name }
                            Value { anchors.right: parent.right; anchors.rightMargin: 10; y: 4; text: stat.modelData.text }
                            Bar {
                                visible: stat.modelData.value >= 0
                                x: 10; y: 25; width: parent.width - 20
                                value: stat.modelData.value
                                color: Style.level(stat.modelData.value)
                            }
                        }
                    }
                }
            }

            Column {
                width: columns.side
                spacing: 16
                Section {
                    title: "VPN"
                    Clickable {
                        width: parent.width; height: 36; radius: 8
                        tip: "Open Network"
                        onClicked: Menu.page = "network"
                        Icon {
                            id: shield
                            x: 10; anchors.verticalCenter: parent.verticalCenter
                            code: Vpn.name ? 0xF0582 : 0xF099E
                            color: !Vpn.publicIp ? Style.dim : Vpn.name ? Style.ok : Style.bad
                        }
                        Value {
                            x: 36; width: parent.width - 46 - ip.implicitWidth
                            anchors.verticalCenter: parent.verticalCenter
                            text: !Vpn.publicIp ? "Checking…" : Vpn.name ? "Protected · " + Vpn.name : "Not protected"
                            color: shield.color
                        }
                        Label { id: ip; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; text: Vpn.publicIp }
                    }
                }
                Section {
                    id: mail
                    title: Mail.unread ? "Mail · " + Mail.unread + " unread" : "Mail"
                    Label { visible: !Mail.messages.length; leftPadding: 10; text: Mail.updated ? "No mail" : "Loading…" }
                    Column {
                        width: parent.width
                        spacing: 2
                        Repeater {
                            // two on laptops, where the battery row needs the room
                            model: Mail.messages.slice(0, battery.visible ? 2 : 3)
                            Clickable {
                                id: msg
                                required property var modelData
                                width: parent.width; height: 32; radius: 8
                                tip: "Read in Mail"
                                onClicked: { Menu.mailId = modelData.id; Menu.page = "activity" }
                                Rectangle {
                                    visible: msg.modelData.unread
                                    x: 10; anchors.verticalCenter: parent.verticalCenter
                                    width: 6; height: 6; radius: 3; color: Style.accent
                                }
                                Value {
                                    x: 24; width: parent.width - 34 - sender.width
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: msg.modelData.subject
                                    color: msg.modelData.unread ? Style.fg : Style.dim
                                }
                                Label {
                                    id: sender
                                    width: Math.min(implicitWidth, 110)
                                    anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                                    text: msg.modelData.from
                                }
                            }
                        }
                    }
                }
                Section {
                    id: battery
                    readonly property var dev: UPower.displayDevice
                    visible: dev.isLaptopBattery
                    title: "Battery"
                    Clickable {
                        width: parent.width; height: 36; radius: 8
                        tip: "Open Power & display"
                        onClicked: Menu.page = "power"
                        Label {
                            x: 10; y: 6
                            readonly property var d: battery.dev
                            text: d.state === UPowerDeviceState.Discharging ? Style.duration(d.timeToEmpty) + " left"
                                : d.state === UPowerDeviceState.Charging ? "Charging · full in " + Style.duration(d.timeToFull)
                                : d.state === UPowerDeviceState.FullyCharged ? "Full" : "Plugged in"
                        }
                        Value { anchors.right: parent.right; anchors.rightMargin: 10; y: 4; text: SysMon.bat.capacity + "%" }
                        Bar {
                            x: 10; y: 25; width: parent.width - 20
                            value: SysMon.bat.capacity / 100
                            color: SysMon.bat.capacity <= 15 ? Style.bad : SysMon.bat.capacity <= 30 ? Style.warn : Style.accent
                        }
                    }
                }
            }
        }

        // mini player
        Item {
            visible: !!home.player
            y: parent.height - height
            width: parent.width; height: 52
            Clickable {
                width: parent.width - controls.width - 12; height: parent.height; radius: 10
                tip: home.player?.canRaise ? "Show player window" : "Open media"
                onClicked: home.player.canRaise ? home.player.raise() : Menu.page = "media"
                ClippingRectangle {
                    id: cover
                    x: 8; anchors.verticalCenter: parent.verticalCenter
                    width: 38; height: 38; radius: 6
                    color: Style.surface
                    Image { anchors.fill: parent; source: home.player?.trackArtUrl ?? ""; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(76, 76) }
                }
                Column {
                    x: cover.x + cover.width + 12; width: parent.width - x - 10
                    anchors.verticalCenter: parent.verticalCenter
                    Value { width: parent.width; text: home.player?.trackTitle || "Nothing playing" }
                    Label { width: parent.width; text: home.player?.trackArtist ?? "" }
                }
            }
            Row {
                id: controls
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                GlyphButton { glyph: "◁"; size: 18; tip: "Previous"; enabled: home.player?.canGoPrevious ?? false; onClicked: home.player.previous() }
                GlyphButton {
                    glyph: home.player?.isPlaying ? "❚❚" : "▶"; size: 18
                    tip: home.player?.isPlaying ? "Pause" : "Play"
                    enabled: home.player?.canTogglePlaying ?? false
                    onClicked: home.player.togglePlaying()
                }
                GlyphButton { glyph: "▷"; size: 18; tip: "Next"; enabled: home.player?.canGoNext ?? false; onClicked: home.player.next() }
            }
        }
    }

    // ── search results ──
    Label {
        visible: home.searching && !home.query
        anchors.centerIn: parent
        text: "Type to search · ↑ ↓ to pick · Enter to open · Esc to go back"
    }
    ListView {
        id: resultList
        visible: home.searching
        y: search.height + 12
        width: parent.width
        height: parent.height - y
        clip: true
        spacing: 4
        model: home.results
        delegate: Clickable {
            id: row
            required property var modelData
            width: ListView.view.width; height: 46; radius: 8
            focusable: false
            active: ListView.isCurrentItem
            // Hover only highlights; Enter opens the keyboard selection (↑/↓), never the row under the mouse.
            onClicked: home.activate(modelData)
            Image {
                id: appIcon
                x: 12; anchors.verticalCenter: parent.verticalCenter
                width: 24; height: 24
                sourceSize: Qt.size(48, 48)
                visible: row.modelData.kind === "app" && status === Image.Ready
                source: row.modelData.kind === "app" ? Quickshell.iconPath(row.modelData.entry.icon, true) : ""
            }
            Icon {
                x: 16; anchors.verticalCenter: parent.verticalCenter
                visible: !appIcon.visible
                code: ({ web: 0xF059F, page: 0xF035C, calc: 0xF00EC })[row.modelData.kind] ?? 0xF003B
                color: Style.dim
            }
            Value { x: 48; y: 6; width: parent.width - 60; text: row.modelData.label }
            Label { x: 48; y: 25; width: parent.width - 60; text: row.modelData.detail ?? "" }
        }
    }
}
