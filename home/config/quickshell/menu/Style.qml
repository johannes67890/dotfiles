pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// One surface level: #171717 like Ghostty/Spotify/Vesktop, a fill only on what you can click,
// the KDE accent for what's on or selected, and ok/warn/bad strictly for state.
Singleton {
    id: root
    readonly property color bg: "#171717"
    readonly property color surface: "#222222"    // hover / pressed / button fill
    readonly property color surfaceHi: "#2c2c2c"
    readonly property color line: "#2c2c2c"       // rare dividers
    readonly property color dim: "#9a9a9a"
    readonly property color fg: "#f2f2f2"
    readonly property color ok: "#5fd38d"
    readonly property color warn: "#f2b84b"
    readonly property color bad: "#ff6b6b"
    // The Plasma accent (System Settings > Colors), followed live.
    property color accent: "#3daee9"
    readonly property color accentSoft: Qt.alpha(accent, 0.16)

    readonly property string font: "Manrope"
    readonly property string iconFont: "FiraCode Nerd Font" // Nerd Font glyphs (Icon, GlyphButton)
    readonly property int title: 26
    readonly property int heading: 15
    readonly property int body: 13
    readonly property int small: 11
    readonly property int tiny: 10 // the floor

    FileView {
        path: Quickshell.env("HOME") + "/.config/kdeglobals"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const m = /^AccentColor=(\d+),(\d+),(\d+)/m.exec(text())
            if (m) root.accent = Qt.rgba(m[1] / 255, m[2] / 255, m[3] / 255, 1)
        }
    }

    // 0..1 load/fill -> colour: accent, then warn above 75 %, bad above 90 %.
    function level(v) { return v > 0.9 ? bad : v > 0.75 ? warn : accent }
    // 0..1 battery charge -> colour: green from 50 %, yellow from 20 %, red below.
    function charge(v) { return v >= 0.5 ? ok : v >= 0.2 ? warn : bad }
    // The same limits for graphs, on a 0..100 scale (% and °C).
    readonly property var levelBands: [{ from: 0, color: accent }, { from: 75, color: warn }, { from: 90, color: bad }]
    readonly property var chargeBands: [{ from: 0, color: bad }, { from: 20, color: warn }, { from: 50, color: ok }]
    function bytes(n) {
        const u = ["B", "KB", "MB", "GB", "TB"]
        let i = 0
        while (n >= 1024 && i < u.length - 1) { n /= 1024; i++ }
        return n.toFixed(i > 1 ? 1 : 0) + " " + u[i]
    }
    function ago(seconds) {
        const d = Math.floor(seconds / 86400)
        if (d > 0) return d + (d === 1 ? " day" : " days")
        const h = Math.floor(seconds / 3600)
        return h > 0 ? h + " h" : Math.max(1, Math.floor(seconds / 60)) + " min"
    }
    function duration(s) {
        const d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60)
        return (d ? d + "d " : "") + (h ? h + "h " : "") + m + "m"
    }
}
