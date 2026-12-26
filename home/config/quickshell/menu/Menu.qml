pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth

Singleton {
    id: root
    property bool showing: false
    property string page: "home"
    property string tab: "" // requested tab on pages that have tabs (System, Nix)
    property string search: "" // text for Home's search box, set over IPC
    property string nixQuery: "" // text for the Nix page's package search, set over IPC
    property string mailId: "" // a mail Home asked Activity to open

    // Sidebar order; Alt+1..9, Alt+0 cover the first ten. Session sits apart at the bottom.
    // Bluetooth only shows on machines that have an adapter.
    readonly property var pages: [
        { id: "home", label: "Home", code: 0xF02DC },
        { id: "media", label: "Media", code: 0xF075A },
        { id: "activity", label: "Mail", code: 0xF01EE },
        { id: "network", label: "Network", code: 0xF05A9 },
        { id: "bluetooth", label: "Bluetooth", code: 0xF00AF },
        { id: "audio", label: "Audio", code: 0xF057E },
        { id: "system", label: "System", code: 0xF035B },
        { id: "power", label: "Power & display", code: 0xF0079 },
        { id: "docker", label: "Docker", code: 0xF0868 },
        { id: "nix", label: "NixOS", code: 0xF1105 }
    ].filter(p => p.id !== "bluetooth" || Bluetooth.defaultAdapter)
    // Page ids that may be opened (over IPC too): the sidebar's plus Session.
    function known(id) { return id === "session" || pages.some(p => p.id === id) }

    function toggle() {
        if (!showing) page = "home" // reopen on the search bar
        showing = !showing
    }
    function step(d) {
        const ids = pages.map(p => p.id).concat("session")
        page = ids[(ids.indexOf(page) + d + ids.length) % ids.length]
    }
    // Page keys while the menu is open: Alt+1..9, Alt+0 and Ctrl+(Shift+)Tab. Returns true when handled.
    // Handled as key events because QML Shortcuts never fire in the layer-shell overlay.
    function navKey(event) {
        if ((event.modifiers & Qt.AltModifier) && event.key >= Qt.Key_0 && event.key <= Qt.Key_9) {
            const i = (event.key - Qt.Key_0 + 9) % 10 // 1 -> first page, 0 -> tenth
            if (pages[i]) page = pages[i].id
            return true
        }
        if ((event.modifiers & Qt.ControlModifier) && (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)) {
            step(event.key === Qt.Key_Backtab || (event.modifiers & Qt.ShiftModifier) ? -1 : 1)
            return true
        }
        return false
    }
    function run(cmd) {
        showing = false
        Quickshell.execDetached(cmd)
    }
    function copy(s) { Quickshell.execDetached(["wl-copy", "--", s]) }

    // Two-click confirm for destructive actions: the first click arms `key` for 3 s, the second returns true.
    property string confirming: ""
    Timer { id: disarm; interval: 3000; onTriggered: root.confirming = "" }
    function confirm(key) {
        if (confirming === key) { confirming = ""; disarm.stop(); return true }
        confirming = key
        disarm.restart()
        return false
    }
}
