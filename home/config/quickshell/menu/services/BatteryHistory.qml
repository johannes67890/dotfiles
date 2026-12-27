pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "history.js" as History

// Battery % over the last 30 days. UPower records it but drops anything older than a week,
// so its readings are copied to ~/.local/state/quickshell-menu/battery.json every hour.
Singleton {
    id: root
    readonly property int days: 30
    property var readings: []    // [[time, %, state]], oldest first
    property real updated: 0

    FileView { id: file; path: Settings.dir + "/battery.json"; blockLoading: true; printErrors: false }
    Component.onCompleted: try { readings = JSON.parse(file.text()) } catch (e) {} // no log yet

    Process {
        id: proc
        command: ["sh", "-c", `
            dev=$(busctl --system --json=short call org.freedesktop.UPower /org/freedesktop/UPower org.freedesktop.UPower EnumerateDevices \\
                | jq -r '.data[0][] | select(test("/battery_"))' | head -1)
            [ -n "$dev" ] && busctl --system --json=short call org.freedesktop.UPower "$dev" org.freedesktop.UPower.Device GetHistory suu charge 604800 100000
        `]
        stdout: StdioCollector {
            onStreamFinished: {
                let fresh = []
                try { fresh = JSON.parse(text).data[0] } catch (e) { return } // no battery
                root.readings = History.merge(root.readings, fresh, Date.now() / 1000, root.days)
                root.updated = Date.now()
                file.setText(JSON.stringify(root.readings))
            }
        }
    }
    function refresh() { if (!proc.running && Date.now() - updated > 60000) proc.running = true }
    Timer { interval: 3600000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.refresh() }
}
