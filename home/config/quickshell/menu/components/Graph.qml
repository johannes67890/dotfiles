import QtQuick
import qs
import "../services/history.js" as History

// Shared line graph over time (System, Power). Hover, or step() from the keyboard, sets `readout` to the time and value there.
// points: [{ t, v, v2? }], t in seconds, oldest first; v2 is an optional second (dim) series.
Canvas {
    id: g
    property var points: []
    property real span: 300               // seconds shown, up to the last point
    property real gap: 30                 // points further apart than this are not joined
    property real max: 0                  // 0 = scale to the data
    property var format: v => String(Math.round(v))
    property color color: Style.accent
    property var bands: []                // [{ from, color }] ascending: colours the line by value instead of `color`
    property var guides: []               // values that get a labelled line

    readonly property real end: points.length ? points[points.length - 1].t : 0
    readonly property real ceiling: points.reduce((m, p) => Math.max(m, p.v, p.v2 ?? 0), Math.max(max, 1e-9))
    readonly property int y0: 12
    function xOf(t) { return width * (1 - (end - t) / span) }
    function yOf(v) { return y0 + (height - y0) * (1 - Math.min(1, v / ceiling)) }
    function colorAt(v) { return bands.reduce((c, b) => v >= b.from ? b.color : c, color) }

    property real cursorX: -1             // < 0 = nothing pointed at
    readonly property var picked: cursorX < 0 || width <= 0 ? null : History.pick(points, end - span + cursorX / width * span, gap, span / width * 4)
    readonly property string readout: !picked ? ""
        : picked.v === undefined ? "No readings " + (picked.from ? clock(picked.from) + "–" : "before ") + clock(picked.to)
        : clock(picked.t) + "   " + format(picked.v) + (picked.v2 === undefined ? "" : "  " + format(picked.v2))
    function clock(t) { return Qt.formatDateTime(new Date(t * 1000), span > 3600 ? "ddd HH:mm" : "HH:mm:ss") }
    // Left / right: the next point at least a few pixels away; past the newest one, back to the current value.
    function step(d) {
        let i = picked?.v === undefined ? points.length : points.indexOf(picked)
        const x = i < points.length ? xOf(points[i].t) : width + 4
        do i += d; while (points[i] && Math.abs(xOf(points[i].t) - x) < 4)
        if (points[i]) cursorX = Math.max(0, xOf(points[i].t))
        else if (d > 0) cursorX = -1
    }

    implicitHeight: 120
    onPointsChanged: requestPaint()
    onSpanChanged: requestPaint()
    onBandsChanged: requestPaint()
    onColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    HoverHandler {
        onPointChanged: if (hovered) g.cursorX = point.position.x
        onHoveredChanged: if (!hovered) g.cursorX = -1
    }
    Rectangle {
        visible: g.picked !== null
        x: Math.round(g.picked?.v === undefined ? g.cursorX : g.xOf(g.picked.t))
        y: g.y0; width: 1; height: g.height - g.y0
        color: Style.dim
    }
    Repeater {
        model: g.picked?.v === undefined ? [] : g.picked.v2 === undefined ? [g.picked.v] : [g.picked.v2, g.picked.v]
        Rectangle {
            required property real modelData
            required property int index
            readonly property bool second: index === 0 && g.picked?.v2 !== undefined
            x: g.picked ? g.xOf(g.picked.t) - 5 : 0; y: g.yOf(modelData) - 5
            width: 10; height: 10; radius: 5
            color: second ? Style.dim : g.colorAt(modelData)
            border.width: 2; border.color: Style.bg
        }
    }

    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        ctx.strokeStyle = Style.line
        ctx.fillStyle = Style.dim
        ctx.font = Style.tiny + "px '" + Style.font + "'"
        ctx.lineWidth = 1
        for (const v of [0, ceiling].concat(guides.length ? guides : [ceiling / 2])) {
            const y = Math.min(height - 0.5, Math.round(yOf(v)) + 0.5)
            ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(width, y); ctx.stroke()
            if (v === ceiling || guides.includes(v)) ctx.fillText(format(v), 2, y - 3)
        }

        let ink = color
        if (bands.length) {
            ink = ctx.createLinearGradient(0, yOf(ceiling), 0, yOf(0))
            const at = v => Math.max(0, Math.min(1, 1 - v / ceiling))
            for (let i = bands.length - 1; i >= 0; i--) {
                if (bands[i].from >= ceiling) continue
                ink.addColorStop(i + 1 < bands.length ? at(bands[i + 1].from) + 0.0001 : 0, bands[i].color)
                ink.addColorStop(at(bands[i].from), bands[i].color)
            }
        }
        ctx.lineJoin = "round" // pointed joins would stick out above the real peak
        const runs = []
        points.forEach((p, i) => { if (i && p.t - points[i - 1].t <= gap) runs[runs.length - 1].push(p); else runs.push([p]) })
        const line = (key, c, fill) => {
            for (const run of runs) {
                const x0 = xOf(run[0].t), x1 = Math.max(x0 + 1.5, xOf(run[run.length - 1].t)) // a lone reading still shows
                ctx.beginPath()
                ctx.moveTo(x0, yOf(run[0][key]))
                for (const p of run) ctx.lineTo(xOf(p.t), yOf(p[key]))
                if (run.length === 1) ctx.lineTo(x1, yOf(run[0][key]))
                ctx.strokeStyle = c
                ctx.lineWidth = 1.5
                ctx.stroke()
                if (!fill) continue
                // Filled in pieces, each in the colour of its own level.
                ctx.globalAlpha = 0.12
                for (let i = 0; i < run.length; ) {
                    const x = xOf(run[i].t), c = colorAt(run[i].v)
                    let to = x1
                    ctx.beginPath()
                    ctx.moveTo(x, height)
                    ctx.lineTo(x, yOf(run[i].v))
                    while (++i < run.length) {
                        ctx.lineTo(to = xOf(run[i].t), yOf(run[i].v))
                        if (String(colorAt(run[i].v)) !== String(c)) break
                    }
                    if (i >= run.length) ctx.lineTo(to = x1, yOf(run[run.length - 1].v))
                    ctx.lineTo(to, height)
                    ctx.closePath()
                    ctx.fillStyle = c
                    ctx.fill()
                }
                ctx.globalAlpha = 1
            }
        }
        if (points.length && points[0].v2 !== undefined) line("v2", Style.dim, false)
        line("v", ink, true)
    }
}
