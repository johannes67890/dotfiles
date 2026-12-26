.pragma library
// Pure helpers for NixSearch.qml; quickshell.nix runs the checks at the bottom with node at build time.

// search.nixos.org's index schema; a 404 from the backend means it was bumped (see search.nixos.org's requests).
var SCHEMA = 52
var AUTH = "Basic YVdWU0FMWHBadjpYOGdQSG56TDUyd0ZFZWt1eHNmUTljU2g=" // base64 of the site's public read-only key aWVSALXpZv:X8gPHnzL52wFEekuxsfQ9cSh, shipped to every browser
function url(channel) { return "https://search.nixos.org/backend/latest-" + SCHEMA + "-nixos-" + channel + "/_search" }

var LIST_FIELDS = {
    packages: ["package_attr_name", "package_pname", "package_pversion", "package_description", "package_maintainers_set", "package_teams_set"],
    options: ["option_name", "option_type", "option_description"]
}
LIST_FIELDS.programs = LIST_FIELDS.packages.concat(["package_programs"])

function uniq(a) { return a.filter(function (x, i) { return a.indexOf(x) === i }) }
function variants(w) { return [w.replace(/_/g, "-"), w.replace(/-/g, "_"), w] }
function kw(kind, field, value, extra) { return { [kind]: { [field]: Object.assign({ value: value }, extra) } } }
function mm(type, query, fields, extra) { return { multi_match: Object.assign({ type: type, query: query, fields: fields }, extra) } }
function rankFeature(field, extra) { return { rank_feature: Object.assign({ field: field }, extra) } }

// Port of search.nixos.org's packagesRanking (via Oliverst8/nixos-package-search's src/search.rs), clause for clause.
function packagesRanking(words) {
    var typed = words.some(function (w) { return w !== "" })
    var last = typed ? words.slice(-1) : []
    var leading = typed && words.length > 1 ? [words.slice(0, -1).join(" ")] : []
    var must = [{ dis_max: { tie_breaker: 0.387, queries: [].concat(
        (words.length > 1 ? [words.join(" ")] : []).map(function (t) {
            return { constant_score: { filter: mm("phrase", t, ["package_description^7.42", "package_longDescription^1"]), boost: 110 } }
        }),
        last.map(function (t) {
            return mm("best_fields", t, ["package_attr_name^0.378", "package_programs^0.441", "package_mainProgram^0.413", "package_pname^0.30000000000000004"],
                { fuzziness: "1", prefix_length: 1, minimum_should_match: "20%", _name: "fuzzy_" + words.join("_") })
        }),
        uniq([].concat.apply([], words.map(variants))).map(function (w) {
            return kw("wildcard", "package_attr_name", "*" + w + "*", { case_insensitive: true })
        })
    ) } }]
    var should = [].concat(
        [kw("term", "package_attr_name", words.join("-"), { boost: 127 })],
        [kw("prefix", "package_attr_name", words.join(""), { boost: 16.4, case_insensitive: true })],
        leading.map(function (t) {
            return mm("cross_fields", t, ["package_pname.edge^3.52", "package_description^1.17", "package_programs^117"], { analyzer: "keyword" })
        }),
        [kw("prefix", "package_pname", words.join(""), { boost: 10.1, case_insensitive: true })],
        [rankFeature("package_repology_repos", { boost: 328, log: { scaling_factor: 5140 } }),
         rankFeature("package_repology_repos", { boost: 5, _name: "popularity_package_repology_repos", saturation: { pivot: 13.5 } })],
        [{ bool: {
            must: [rankFeature("package_dep_count", { sigmoid: { pivot: 7580, exponent: 0.434 } })],
            should: uniq(words).map(function (t) {
                return mm("best_fields", t, ["package_longDescription.edge^12", "package_attr_set^2.97", "package_attr_name.edge^0.307"],
                    { analyzer: "lowercase", boost: 0.128 })
            }),
            boost: 0.364
        } }],
        typed ? [kw("wildcard", "package_programs", words.join("."), { boost: 12.8, case_insensitive: true })] : []
    )
    return { must: must, should: should }
}

// Not in the site: options by dotted name or description, every word required somewhere, short exact names first.
function optionsRanking(words) {
    return {
        must: words.map(function (w) {
            return { dis_max: { queries: [
                mm("best_fields", w, ["option_name.attr_path^3", "option_name.edge^2", "option_description"]),
                kw("wildcard", "option_name", "*" + w + "*", { case_insensitive: true })
            ] } }
        }),
        should: [
            kw("term", "option_name", words.join("."), { boost: 100 }),
            kw("wildcard", "option_name", "*" + words.join("*") + "*", { boost: 20, case_insensitive: true })
        ]
    }
}

function rescore(field) {
    return { window_size: 100, query: { rescore_query_weight: 30.3, rescore_query: { function_score: { script_score: { script: {
        source: "doc['" + field + "'].size() == 0 ? 0 : 1.0 / doc['" + field + "'].value.length()"
    } } } } } }
}

// mode: packages | programs | options. "-word" excludes names containing word.
function buildQuery(mode, text) {
    var all = text.trim().toLowerCase().split(/\s+/).filter(function (w) { return w })
    var words = all.filter(function (w) { return w[0] !== "-" })
    var nameField = mode === "options" ? "option_name" : "package_attr_name"
    var mustNot = uniq([].concat.apply([], all.filter(function (w) { return w[0] === "-" && w.length > 1 })
        .map(function (w) { return variants(w.slice(1)) })))
        .map(function (w) { return kw("wildcard", nameField, "*" + w + "*", { case_insensitive: true }) })
    var r = mode === "options" ? optionsRanking(words)
        : mode === "programs" ? { must: [{ dis_max: { tie_breaker: 0.7, queries: [
              kw("wildcard", "package_programs", words.join(" ") + "*", { case_insensitive: true }),
              { match: { package_programs: words.join(" ") } }] } }], should: [] }
        : packagesRanking(words)
    var body = {
        size: 30,
        track_total_hits: false,
        _source: LIST_FIELDS[mode],
        sort: [{ _score: "desc" }],
        query: { bool: { filter: [{ term: { type: mode === "options" ? "option" : "package" } }], must_not: mustNot, must: r.must, should: r.should } }
    }
    if (mode !== "programs") body.rescore = rescore(nameField)
    return body
}

// One batched lookup of installed pnames.
function installedQuery(pnames) {
    return { size: 1000, track_total_hits: false, _source: ["package_attr_name", "package_pname", "package_pversion"],
             query: { bool: { filter: [{ term: { type: "package" } }, { terms: { package_pname: pnames } }] } } }
}

// "ripgrep-15.2.0" -> { pname, version }, split like builtins.parseDrvName (first "-" before a digit).
// null for things that aren't a package of their own: extra outputs, versionless helpers, desktop files.
function parseStoreName(name) {
    var m = /^(.+?)-(\d.*)$/.exec(name)
    if (!m) return null
    var version = m[2]
    if (/-(man|bin|dev|doc|info|lib|terminfo)$/.test(version)) return null
    return { pname: m[1], version: version }
}

// Numeric where both segments are numbers, else string order. <0 if a is older.
function compareVersions(a, b) {
    var x = String(a).split(/[^0-9A-Za-z]+/), y = String(b).split(/[^0-9A-Za-z]+/)
    for (var i = 0; i < Math.max(x.length, y.length); i++) {
        var p = x[i] ?? "", q = y[i] ?? ""
        if (p === q) continue
        if (/^\d+$/.test(p) && /^\d+$/.test(q)) return Number(p) - Number(q)
        if (p === "") return -1
        if (q === "") return 1
        return p < q ? -1 : 1
    }
    return 0
}

// Repology's name for a package: top-level ones by pname, package sets by their repo prefix, unknown sets not at all.
var REPOLOGY_SETS = [[/^python3\d*Packages$/, "python:"], [/^rPackages$/, "r:"], [/^haskellPackages$/, "haskell:"], [/^perl\d*Packages$/, "perl:"],
                     [/^emacsPackages$/, "emacs:"], [/^vimPlugins$/, "vim:"], [/^ocamlPackages$/, "ocaml:"], [/^lua\w*Packages$/, "lua:"]]
function repologyName(attr, pname) {
    var dot = attr.lastIndexOf(".")
    if (dot < 0) return pname
    var set = attr.slice(0, dot)
    var hit = REPOLOGY_SETS.filter(function (s) { return s[0].test(set) })[0]
    return hit ? hit[1] + pname : ""
}

// Where `to` stops matching `from`, cut back to a segment boundary: ("15.2.0", "15.3.1") -> ["15.", "3.1"].
function versionSplit(from, to) {
    var i = 0
    while (i < from.length && i < to.length && from[i] === to[i]) i++
    while (i > 0 && /[0-9A-Za-z]/.test(to[i - 1])) i--
    return [to.slice(0, i), to.slice(i)]
}

// The attribute most likely meant by an installed pname: same name, else one at the installed version
// (erlang 28.5 is beam28Packages.erlang, not emacsPackages.erlang), else a top-level one, else the shortest.
function pickHit(pname, hits, version) {
    return hits.filter(function (h) { return h.package_pname === pname })
        .sort(function (a, b) {
            var rank = function (h) {
                return (h.package_attr_name === pname ? 0 : 4) + (h.package_pversion === version ? 0 : 2) + (h.package_attr_name.indexOf(".") < 0 ? 0 : 1)
            }
            return rank(a) - rank(b) || a.package_attr_name.length - b.package_attr_name.length
        })[0] ?? null
}

// Attribute names go into a shell command and packages.nix, so nothing else gets through.
function validAttr(s) { return /^[A-Za-z_][A-Za-z0-9_'-]*(\.[A-Za-z_][A-Za-z0-9_'-]*)*$/.test(s ?? "") }

// Option descriptions are HTML / Markdown.
function plain(s) { return (s ?? "").replace(/<[^>]*>/g, "").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&amp;/g, "&").replace(/\s+/g, " ").trim() }

function selfCheck() {
    var eq = function (a, b, what) { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(what + ": " + JSON.stringify(a) + " != " + JSON.stringify(b)) }
    eq(parseStoreName("ripgrep-15.2.0"), { pname: "ripgrep", version: "15.2.0" }, "parse")
    eq(parseStoreName("python3.13-azure-cli-2.79.0"), { pname: "python3.13-azure-cli", version: "2.79.0" }, "parse dotted")
    eq(parseStoreName("nix-zsh-completions-0.5.1-unstable-2025-12-12"), { pname: "nix-zsh-completions", version: "0.5.1-unstable-2025-12-12" }, "parse unstable")
    eq(parseStoreName("jq-1.8.2-man"), null, "parse output")
    eq(parseStoreName("run-func"), null, "parse versionless")
    eq(compareVersions("15.2.0", "16.0.0") < 0, true, "older")
    eq(compareVersions("1.10", "1.9") > 0, true, "numeric")
    eq(compareVersions("2.4.9", "2.4.9"), 0, "equal")
    eq(compareVersions("1.0", "1.0.1") < 0, true, "shorter")
    var hits = [{ package_pname: "firefox", package_attr_name: "firefox-esr" }, { package_pname: "firefox", package_attr_name: "firefox" },
                { package_pname: "ripgrep", package_attr_name: "emacsPackages.ripgrep" }, { package_pname: "ripgrep", package_attr_name: "ripgrep" }]
    eq(pickHit("firefox", hits).package_attr_name, "firefox", "pick exact")
    eq(pickHit("ripgrep", hits.slice(2, 3)).package_attr_name, "emacsPackages.ripgrep", "pick only")
    eq(pickHit("nope", hits), null, "pick none")
    eq(pickHit("erlang", [{ package_pname: "erlang", package_attr_name: "emacsPackages.erlang", package_pversion: "2026" },
                          { package_pname: "erlang", package_attr_name: "beam28Packages.erlang", package_pversion: "28.5" }], "28.5").package_attr_name,
       "beam28Packages.erlang", "pick by version")
    eq([validAttr("python3Packages.requests"), validAttr("_1password-gui"), validAttr("g++"), validAttr("a;rm -rf"), validAttr("$(x)"),
        validAttr(".."), validAttr(""), validAttr("foo.3d"), validAttr("-x")],
       [true, true, false, false, false, false, false, false, false], "validAttr")
    eq(buildQuery("packages", "google chrome").query.bool.should[0], { term: { package_attr_name: { value: "google-chrome", boost: 127 } } }, "exact name")
    eq(buildQuery("packages", "foo -bar_baz").query.bool.must_not.length, 2, "exclusions")
    eq(buildQuery("options", "openssh enable").query.bool.filter[0].term.type, "option", "options filter")
    eq(versionSplit("15.2.0", "16.0.0"), ["", "16.0.0"], "split major")
    eq(versionSplit("1.4.0", "1.4.12"), ["1.4.", "12"], "split patch")
    eq(versionSplit("1.10", "1.11"), ["1.", "11"], "split mid-number")
    eq([repologyName("ripgrep", "ripgrep"), repologyName("python313Packages.requests", "requests"), repologyName("rPackages.roll", "roll"),
        repologyName("kdePackages.bluedevil", "bluedevil")], ["ripgrep", "python:requests", "r:roll", ""], "repologyName")
    eq(plain("<p>Whether to &amp; <code>x</code></p>"), "Whether to & x", "plain")
    return "ok"
}
