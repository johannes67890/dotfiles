pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import "nix.js" as Nix

// nixpkgs search against search.nixos.org's backend, the installed packages' update state,
// and per-package health (Repology, GitHub) fetched when a detail opens.
Singleton {
    id: root
    property string mode: "packages" // packages | programs | options
    property string channel: "unstable" // unstable | 26.05
    property string text: ""
    property var results: []
    property bool busy: false
    property string error: ""

    property var installed: [] // [{ pname, version, attr, latest, update, missing }], updates first
    property var installedAttrs: ({})
    property bool installedReady: false
    property string installedError: ""

    property var current: null // the open detail: { kind, attr|name, doc, repology, commit, loading }
    property string notice: "" // result of the last action, shown on the detail

    readonly property var cache: ({})
    property int cached: 0
    property int seq: 0 // only the latest search may set results

    onModeChanged: { results = []; search() } // other modes' hits have other fields
    onChannelChanged: search()
    onTextChanged: debounce.restart()
    Timer { id: debounce; interval: 150; onTriggered: root.search() }

    function post(channel, body, done) {
        const x = new XMLHttpRequest()
        x.open("POST", Nix.url(channel))
        x.setRequestHeader("Authorization", Nix.AUTH)
        x.setRequestHeader("Content-Type", "application/json")
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE) return
            let hits = null
            try { hits = x.status === 200 ? JSON.parse(x.responseText).hits.hits.map(h => h._source) : null } catch (e) {}
            if (hits) done(hits, "")
            else if (x.status === 200) done(null, "Search failed (not an Elasticsearch response)")
            else if (x.status === 404) done(null, "Search index schema changed, bump SCHEMA in services/nix.js")
            else done(null, x.status ? "Search failed (HTTP " + x.status + ")" : "search.nixos.org unreachable")
        }
        x.send(JSON.stringify(body))
        return x
    }

    function search() {
        debounce.stop()
        const n = ++seq
        const q = text.trim()
        if (!q.split(/\s+/).some(w => w && w[0] !== "-")) { results = []; busy = false; error = ""; return } // nothing to rank by yet
        const key = mode + "|" + channel + "|" + q
        if (cache[key]) { results = cache[key]; busy = false; error = ""; return }
        busy = true
        post(channel, Nix.buildQuery(mode, q), (hits, err) => {
            if (n !== seq) return
            busy = false
            error = err
            results = hits ?? []
            if (!hits) return
            // ponytail: wholesale clear at 200 queries, an LRU if memory ever matters
            if (++cached > 200) { for (const k in cache) delete cache[k]; cached = 1 }
            cache[key] = hits
        })
    }

    // Packages from home-manager's profile (what packages.nix and the host lists install), checked against unstable.
    Process {
        id: profile
        command: ["sh", "-c", "nix-store -q --references $(nix-store -q --references \"$(readlink -f /etc/profiles/per-user/$USER)\")"]
        stdout: StdioCollector {
            onStreamFinished: {
                const seen = {}
                const pkgs = text.trim().split("\n")
                    .map(p => Nix.parseStoreName(p.replace(/^\/nix\/store\/[a-z0-9]+-/, "")))
                    .filter(p => p && !seen[p.pname] && (seen[p.pname] = true))
                root.post("unstable", Nix.installedQuery(pkgs.map(p => p.pname)), (hits, err) => {
                    root.installedError = err
                    if (!hits) return
                    const attrs = {}
                    root.installed = pkgs.map(p => {
                        const h = Nix.pickHit(p.pname, hits, p.version)
                        if (h) attrs[h.package_attr_name] = true
                        return { pname: p.pname, version: p.version, attr: h?.package_attr_name ?? p.pname,
                                 latest: h?.package_pversion ?? "", missing: !h,
                                 update: !!h && Nix.compareVersions(p.version, h.package_pversion) < 0 }
                    }).sort((a, b) => (b.update - a.update) || (a.missing - b.missing) || a.pname.localeCompare(b.pname))
                    root.installedAttrs = attrs
                    root.installedReady = true
                })
            }
        }
    }
    function refreshInstalled() { if (!profile.running) profile.running = true }
    readonly property int updates: installed.filter(p => p.update).length

    function get(url, done) {
        const x = new XMLHttpRequest()
        x.open("GET", url)
        x.setRequestHeader("User-Agent", "quickshell-menu (nix package search)") // Repology asks for one
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE) return
            try { done(x.status === 200 ? JSON.parse(x.responseText) : null) } catch (e) { done(null) }
        }
        x.send()
    }

    // kind: package | option. Health lookups only run for packages and are cached with the detail.
    readonly property var details: ({})
    function open(kind, id) {
        notice = ""
        const key = kind + ":" + channel + ":" + id
        // Cached unless a health lookup came back empty (rate limit, offline): then look again.
        if (details[key] && details[key].repology !== false && details[key].commit !== false) { current = details[key]; return }
        const d = { kind: kind, id: id, key: key, doc: null, repology: null, commit: null, loading: true }
        current = d
        const field = kind === "option" ? "option_name" : "package_attr_name"
        post(channel, { size: 1, query: { bool: { filter: [{ term: { type: kind } }, { term: { [field]: id } }] } } }, (hits, err) => {
            const doc = hits?.[0] ?? null
            if (doc) details[key] = d // failures aren't cached, so reopening retries
            const done = patch => { Object.assign(d, patch); if (current?.key === key) current = Object.assign({}, current, patch) }
            done({ doc: doc, loading: false, error: doc ? "" : err || "Not found" })
            if (kind !== "package" || !doc) return
            const project = Nix.repologyName(id, doc.package_pname)
            if (!project) done({ repology: false })
            else get("https://repology.org/api/v1/project/" + encodeURIComponent(project), r => {
                // A project without a nixpkgs entry is a namesake, not this package.
                const newest = r?.some(e => e.repo.startsWith("nix_")) ? r.find(e => e.status === "newest")?.version : ""
                // Repology's nix_unstable follows nixpkgs master, which runs ahead of the channel the index reflects.
                done({ repology: newest ? { newest: newest, master: r.find(e => e.repo === "nix_unstable")?.version ?? "" } : false })
            })
            const file = (doc.package_position ?? "").replace(/:\d+$/, "")
            // null while checking, false when unknown (no position, or GitHub's 60/h anonymous limit)
            if (!file) done({ commit: false })
            else get("https://api.github.com/repos/NixOS/nixpkgs/commits?per_page=1&path=" + encodeURIComponent(file), r => {
                const c = r?.[0]?.commit
                done({ commit: c ? { date: Date.parse(c.committer.date), message: c.message.split("\n")[0], file: file.split("/").pop() } : false })
            })
        })
    }
    function close() { current = null; notice = "" }

    function copy(s) { Menu.copy(s); notice = "Copied " + s }
    function tryIt(attr) {
        if (!Nix.validAttr(attr)) return
        Menu.run(["ghostty", "-e", "env", "NIXPKGS_ALLOW_UNFREE=1", "nix", "shell", "--impure", "nixpkgs#" + attr])
    }
    function sourceUrl(doc) { return "https://github.com/NixOS/nixpkgs/blob/master/" + (doc.package_position || doc.option_source || "").replace(/:(\d+)$/, "#L$1") }

    // Appends the attribute to home/shared/packages.nix (before the list's closing "  ];"), once; the rebuild is yours.
    Process {
        id: adder
        stdout: StdioCollector { onStreamFinished: root.notice = text.trim() }
        stderr: StdioCollector { onStreamFinished: if (text.trim()) root.notice = text.trim() }
    }
    function addToPackages(attr) {
        if (!Nix.validAttr(attr) || adder.running) return
        adder.command = ["sh", "-c", `
            f="$2"
            awk -v a="$1" '{ sub(/#.*/, ""); for (i = 1; i <= NF; i++) if ($i == a) found = 1 } END { exit !found }' "$f" \
                && { echo "Already in packages.nix"; exit 0; }
            n=$(grep -n '^  \\];' "$f" | tail -1 | cut -d: -f1)
            [ -n "$n" ] || { echo "No '  ];' line in $f" >&2; exit 1; }
            {
                head -n $((n - 1)) "$f"
                grep -q '# --- Added from quickshell ---' "$f" || printf '\\n    # --- Added from quickshell ---\\n'
                printf '    %s\\n' "$1"
                tail -n +"$n" "$f"
            } > "$f.tmp" && mv "$f.tmp" "$f" && echo "Added to packages.nix, rebuild to install"
        `, "sh", attr, Quickshell.env("HOME") + "/dotfiles/home/shared/packages.nix"]
        adder.running = true
    }
}
