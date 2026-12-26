pragma Singleton
import QtQuick
import Quickshell
import qs

// Open-Meteo (no API key) for Copenhagen; refreshed on open when older than 15 min.
Singleton {
    id: root

    property bool ready: false
    property string error: ""
    property real temp: 0
    property int code: 0
    property var hours: [] // [{ time, temp, code }]
    property real updated: 0

    function describe(c) {
        if (c === 0) return "Clear"
        if (c <= 2) return "Partly cloudy"
        if (c === 3) return "Cloudy"
        if (c <= 48) return "Fog"
        if (c <= 57) return "Drizzle"
        if (c <= 67) return "Rain"
        if (c <= 77) return "Snow"
        if (c <= 82) return "Showers"
        if (c <= 86) return "Snow showers"
        return "Thunder"
    }
    // Nerd Font md-weather-* glyphs
    function glyph(c) {
        if (c === 0) return 0xF0599
        if (c <= 2) return 0xF0595
        if (c === 3) return 0xF0590
        if (c <= 48) return 0xF0591
        if (c <= 67 || (c >= 80 && c <= 82)) return 0xF0597
        if (c <= 86) return 0xF0598
        return 0xF0593
    }

    function refresh() {
        const xhr = new XMLHttpRequest()
        xhr.open("GET", `https://api.open-meteo.com/v1/forecast?latitude=55.68&longitude=12.57`
            + "&current=temperature_2m,weather_code"
            + "&hourly=temperature_2m,weather_code&forecast_hours=7&timezone=auto")
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            if (xhr.status !== 200) { error = "Weather unavailable"; return }
            try {
                const d = JSON.parse(xhr.responseText)
                temp = d.current.temperature_2m
                code = d.current.weather_code
                hours = d.hourly.time.slice(1).map((t, i) => ({
                    time: t.slice(11, 16),
                    temp: d.hourly.temperature_2m[i + 1],
                    code: d.hourly.weather_code[i + 1]
                }))
            } catch (e) { error = "Weather unavailable"; return }
            updated = Date.now()
            error = ""
            ready = true
        }
        xhr.send()
    }

    function refreshIfStale() { if (Menu.showing && Date.now() - updated > 15 * 60 * 1000) refresh() }
    Component.onCompleted: refreshIfStale() // created lazily, i.e. after the menu already opened
    Connections { target: Menu; function onShowingChanged() { root.refreshIfStale() } }
}
