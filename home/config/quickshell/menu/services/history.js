.pragma library
// History maths for the graphs. Times are seconds since epoch, oldest first. The build runs selfCheck().

// Battery readings further apart than this span sleep, power off or a level held on the charger.
// shortcut: a shorter sleep still counts as use (1 % normally takes 5-12 min); compare with UPower's 30 s "rate" history if that skews the figures.
var BREAK = 900

// UPower's readings [time, %, state] added to the saved ones, without duplicates and unknown readings, last `days` only.
function merge(saved, fresh, now, days) {
    var seen = {}
    return saved.concat(fresh).filter(function (p) {
        if (seen[p[0]] || p[0] <= now - days * 86400 || p[2] === 0 || !(p[1] > 0)) return false
        return seen[p[0]] = true
    }).sort(function (a, b) { return a[0] - b[0] })
}

// Time on battery (s) and % used between two times: only steps that were discharging (state 2) with no gap.
function drain(points, from, to) {
    var d = { seconds: 0, used: 0 }
    for (var i = 1; i < points.length; i++) {
        var a = points[i - 1], b = points[i]
        if (a[0] < from || a[0] >= to || a[2] !== 2 || b[2] !== 2 || b[1] > a[1] || b[0] - a[0] > BREAK) continue
        d.seconds += b[0] - a[0]
        d.used += a[1] - b[1]
    }
    // How long 100 % would have lasted; under 10 % used it is noise.
    d.life = d.used >= 10 ? d.seconds * 100 / d.used : null
    return d
}

// One drain() per calendar day, the last one today.
function perDay(points, count, now) {
    var n = new Date(now * 1000), out = []
    for (var i = count - 1; i >= 0; i--) {
        var from = new Date(n.getFullYear(), n.getMonth(), n.getDate() - i) / 1000
        var d = drain(points, from, new Date(n.getFullYear(), n.getMonth(), n.getDate() - i + 1) / 1000)
        d.t = from
        out.push(d)
    }
    return out
}

// Mean of each key over the records that have it, stamped with the last record's time.
function average(records) {
    var sum = {}, n = {}, out = {}
    records.forEach(function (r) { for (var k in r) { sum[k] = (sum[k] || 0) + r[k]; n[k] = (n[k] || 0) + 1 } })
    for (var k in sum) out[k] = Number((sum[k] / n[k]).toPrecision(4))
    out.t = Math.round(records[records.length - 1].t)
    return out
}

// Low / average / peak of [{ t, v, v2 }]. The average is weighted by time, because samples are not evenly spaced.
function stats(points, gap) {
    if (!points.length) return null
    var s = { low: Infinity, avg: 0, peak: -Infinity, peak2: -Infinity }, time = 0
    points.forEach(function (p, i) {
        s.low = Math.min(s.low, p.v)
        s.peak = Math.max(s.peak, p.v)
        if (p.v2 !== undefined) s.peak2 = Math.max(s.peak2, p.v2)
        var dt = i ? p.t - points[i - 1].t : 0
        if (dt > gap) return
        s.avg += dt * (p.v + (i ? points[i - 1].v : 0)) / 2
        time += dt
    })
    s.avg = time ? s.avg / time : points[points.length - 1].v
    return s
}

// The point nearest to time t, or { from, to } when t falls in a gap. `snap`: seconds around a point that still count as it.
function pick(points, t, gap, snap) {
    var i = 0
    while (i < points.length && points[i].t < t) i++
    var a = points[i - 1], b = points[i]
    var p = !a ? b : !b ? a : t - a.t < b.t - t ? a : b
    if (!p) return null
    if (Math.abs(p.t - t) > snap && (!a || !b || b.t - a.t > gap)) return { from: a && a.t, to: b && b.t }
    return p
}

function selfCheck() {
    var eq = function (a, b, what) { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(what + ": " + JSON.stringify(a) + " != " + JSON.stringify(b)) }
    var noon = new Date(2026, 5, 10, 12) / 1000, day = 86400

    eq(merge([[100, 50, 2]], [[200, 49, 2], [100, 50, 2], [150, 0, 2], [160, 40, 0]], 300, 30), [[100, 50, 2], [200, 49, 2]], "merge")
    eq(merge([[100, 50, 2]], [], 100 + 30 * day, 30), [], "prune")

    // 20 % in 2 x 800 s, then asleep, then charging, then 2 % more
    var use = [[0, 80, 2], [800, 70, 2], [1600, 60, 2], [20000, 55, 2], [20500, 57, 1], [21000, 60, 1], [21500, 59, 2], [22000, 57, 2]]
    eq(drain(use, 0, 1e9), { seconds: 2100, used: 22, life: 2100 * 100 / 22 }, "drain")
    eq(drain(use, 21000, 1e9).life, null, "too little use")
    eq(drain([[0, 80, 2], [1200, 79, 2], [1500, 78, 2]], 0, 1e9).seconds, 300, "a 20 min step is sleep")

    var days = perDay([[noon - day, 90, 2], [noon - day + 800, 70, 2], [noon, 60, 2], [noon + 500, 58, 2]], 3, noon + 600)
    eq(days.map(function (d) { return d.used }), [0, 20, 2], "per day")
    eq(days.map(function (d) { return d.life }), [null, 4000, null], "life per day")

    eq(average([{ t: 1, cpu: 0.2, "rx:a": 10 }, { t: 3, cpu: 0.4 }]), { t: 3, cpu: 0.3, "rx:a": 10 }, "average")
    eq(stats([{ t: 0, v: 0 }, { t: 10, v: 0 }, { t: 12, v: 6 }, { t: 500, v: 3 }], 30), { low: 0, avg: 0.5, peak: 6, peak2: null }, "stats")
    eq(stats([], 30), null, "stats empty")

    var pts = [{ t: 10, v: 1 }, { t: 20, v: 2 }, { t: 100, v: 3 }]
    eq(pick(pts, 14, 30, 1).v, 1, "pick nearest")
    eq(pick(pts, 60, 30, 1), { from: 20, to: 100 }, "pick gap")
    eq(pick(pts, 99.5, 30, 1).v, 3, "pick snaps at a gap's edge")
    eq(pick(pts, 2, 30, 1), { to: 10 }, "pick before the first")
    eq(pick([], 2, 30, 1), null, "pick empty")
}
