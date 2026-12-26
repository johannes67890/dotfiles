import QtQuick
import QtQuick.Controls.Basic as C
import qs
import qs.components
import qs.services
import "../services/nix.js" as Nix

// NixOS: nixpkgs search (installed packages and their update state while the search is empty) and the system info.
Item {
    id: page
    // The last search survives closing the menu; the field picks it back up.
    Component.onCompleted: { NixInfo.refresh(); NixSearch.close(); NixSearch.refreshInstalled(); search.text = NixSearch.text; useQuery() }
    // A search asked for over IPC (menu nix <text>).
    function useQuery() { if (Menu.nixQuery) { tabs.current = "packages"; NixSearch.close(); search.text = Menu.nixQuery; Menu.nixQuery = ""; search.field.forceActiveFocus() } }
    Connections { target: Menu; function onNixQueryChanged() { page.useQuery() } }
    function back() { if (tabs.current !== "packages" || !NixSearch.current) return false; NixSearch.close(); search.field.forceActiveFocus(); return true }
    function openUrl(u) { if (/^https?:\/\//.test(u)) { Qt.openUrlExternally(u); Menu.showing = false } }
    // A terminal that stays open after a fixed command (never data in `script`).
    function term(script) { Menu.run(["ghostty", "-e", "sh", "-c", script + "; exec $SHELL"]) }
    function updateFlake() { term("cd ~/dotfiles && nix flake update") }

    readonly property var d: NixSearch.current
    readonly property bool searching: NixSearch.text.trim() !== ""
    readonly property real nixpkgsAge: NixInfo.inputs.find(i => i.name === "nixpkgs")?.modified ?? 0

    readonly property var rows: {
        if (!searching) return NixSearch.installed.map(p => ({
            kind: "package", id: p.attr, title: p.attr, right: p.version, to: p.update ? p.latest : "",
            sub: p.missing ? "Not on unstable under this name: renamed, removed, or a local wrapper" : "",
            badges: p.missing ? ["NOT FOUND"] : p.update ? ["UPDATE"] : []
        }))
        if (NixSearch.mode === "options") return NixSearch.results.map(o => ({
            kind: "option", id: o.option_name, title: o.option_name, right: "",
            sub: (o.option_type ? o.option_type + " · " : "") + Nix.plain(o.option_description), badges: []
        }))
        return NixSearch.results.map(p => ({
            kind: "package", id: p.package_attr_name, title: p.package_attr_name, right: p.package_pversion,
            sub: NixSearch.mode === "programs" ? (p.package_programs ?? []).join("  ") : p.package_description ?? "",
            badges: (NixSearch.installedAttrs[p.package_attr_name] ? ["INSTALLED"] : [])
                .concat((p.package_maintainers_set ?? []).length || (p.package_teams_set ?? []).length ? [] : ["UNMAINTAINED"])
        }))
    }
    function openRow(r) { if (r) NixSearch.open(r.kind, r.id) }

    component Tag: Badge { tone: ({ INSTALLED: "ok", UNMAINTAINED: "warn", "NOT FOUND": "bad", UPDATE: "accent" })[text] ?? "" }

    // Label / value rows for the detail: { k, v, badge, color, url }; a row with a url opens it.
    component Facts: Column {
        property var rows: []
        width: parent.width
        Repeater {
            model: parent.rows.filter(r => r.v)
            Clickable {
                required property var modelData
                width: parent.width; height: Math.max(k.height, v.height) + 10; radius: 6
                enabled: !!modelData.url
                opacity: 1
                tip: modelData.url ? "Open " + modelData.url.replace(/^https:\/\/(www\.)?/, "").split("/")[0] : ""
                onClicked: page.openUrl(modelData.url)
                Label { id: k; x: 8; y: 5; width: 120; text: parent.modelData.k }
                Tag { id: b; x: 136; y: 3; visible: !!parent.modelData.badge; text: parent.modelData.badge ?? "" }
                Value {
                    id: v
                    x: 136 + (b.visible ? b.width + 8 : 0); y: 5; width: parent.width - x - 8
                    text: parent.modelData.v; color: parent.modelData.color ?? Style.fg
                    wrapMode: Text.Wrap; maximumLineCount: 8
                }
            }
        }
    }

    Row {
        id: header
        width: parent.width
        Title { width: parent.width - tabs.width; text: "NixOS"; anchors.verticalCenter: parent.verticalCenter }
        Tabs {
            id: tabs
            fromMenu: true
            model: [{ id: "packages", label: "Packages" }, { id: "system", label: "System" }]
            onCurrentChanged: if (current === "packages" && !page.d) search.field.forceActiveFocus()
        }
    }

    // Packages: search, results or installed list
    Item {
        visible: tabs.current === "packages" && !page.d
        enabled: visible // a hidden Field would keep focus and eat Esc and the h/j/k/l keys
        y: header.height + 12
        width: parent.width
        height: parent.height - y

        SearchBox {
            id: search
            width: parent.width
            field.focus: true
            placeholder: NixSearch.mode === "options" ? "NixOS options, e.g. openssh enable"
                : NixSearch.mode === "programs" ? "Which package has this command, e.g. rg"
                : "Search nixpkgs, -word excludes"
            status: NixSearch.busy ? "Searching…" : page.searching ? NixSearch.results.length + (NixSearch.results.length === 30 ? "+" : "") + " hits" : ""
            onTextChanged: NixSearch.text = text
            onMoved: delta => delta > 0 ? list.incrementCurrentIndex() : list.decrementCurrentIndex()
            onAccepted: page.openRow(page.rows[list.currentIndex])
        }

        Item {
            id: bar
            y: search.height + 10
            width: parent.width; height: 32
            Tabs {
                model: [{ id: "packages", label: "Packages" }, { id: "programs", label: "Programs" }, { id: "options", label: "Options" }]
                current: NixSearch.mode
                onCurrentChanged: NixSearch.mode = current
            }
            Tabs {
                anchors.right: parent.right
                model: [{ id: "unstable", label: "Unstable" }, { id: "26.05", label: "26.05" }]
                current: NixSearch.channel
                onCurrentChanged: NixSearch.channel = current
            }
        }

        Item {
            id: listHeader
            y: bar.y + bar.height + 10
            width: parent.width; height: 26
            Label {
                width: parent.width - (flakePill.visible ? flakePill.width + 10 : 0)
                anchors.verticalCenter: parent.verticalCenter
                color: NixSearch.error || (!page.searching && NixSearch.installedError) ? Style.bad : Style.dim
                text: NixSearch.error ? NixSearch.error
                    : page.searching ? (NixSearch.mode === "options" ? "Options · " : NixSearch.mode === "programs" ? "Programs · " : "Packages · ") + NixSearch.channel
                    : NixSearch.installedError ? NixSearch.installedError
                    : !NixSearch.installedReady ? "Reading installed packages…"
                    : "Installed · " + NixSearch.installed.length + " packages · " + NixSearch.updates + " with updates"
                      + (page.nixpkgsAge ? " · nixpkgs input " + Style.ago((Date.now() - page.nixpkgsAge) / 1000) + " old" : "")
            }
            Pill {
                id: flakePill
                visible: !page.searching && NixSearch.updates > 0
                anchors.right: parent.right
                implicitHeight: 26
                label: "Update flake"
                tip: "Run nix flake update in a terminal"
                onClicked: page.updateFlake()
            }
        }

        ListView {
            id: list
            y: listHeader.y + listHeader.height + 8
            width: parent.width
            height: parent.height - y
            clip: true
            spacing: 4
            model: page.rows
            C.ScrollBar.vertical: Scroller {}
            delegate: Clickable {
                id: row
                required property var modelData
                readonly property bool twoLine: modelData.sub !== ""
                width: ListView.view.width - 14; height: twoLine ? 46 : 34; radius: 8
                focusable: false
                active: ListView.isCurrentItem
                onClicked: page.openRow(modelData)
                Value {
                    x: 14; y: row.twoLine ? 6 : (row.height - height) / 2
                    width: parent.width - 28 - ver.width - badges.width - 20
                    text: row.modelData.title; font.weight: Font.DemiBold
                }
                Label {
                    visible: row.twoLine
                    x: 14; y: 26; width: parent.width - 28 - badges.width - 10
                    text: row.modelData.sub
                }
                Row {
                    id: badges
                    anchors.right: ver.left; anchors.rightMargin: 10; y: row.twoLine ? 6 : (row.height - height) / 2
                    spacing: 6
                    Repeater { model: row.modelData.badges; Tag { required property string modelData; text: modelData } }
                }
                // An update shows installed → latest with only the changed segments lit, so its size reads at a glance.
                Row {
                    id: ver
                    anchors.right: parent.right; anchors.rightMargin: 14; y: row.twoLine ? 8 : (row.height - height) / 2
                    readonly property var split: row.modelData.to ? Nix.versionSplit(row.modelData.right, row.modelData.to) : null
                    Label { text: row.modelData.right; font.features: { "tnum": 1 } }
                    Label { visible: !!ver.split; text: "  →  " }
                    Label { visible: !!ver.split; text: ver.split?.[0] ?? ""; font.features: { "tnum": 1 } }
                    Label { visible: !!ver.split; text: ver.split?.[1] ?? ""; color: Style.accent; font.weight: Font.Bold; font.features: { "tnum": 1 } }
                }
            }
        }
        Label {
            anchors.centerIn: list
            visible: list.count === 0 && page.searching && !NixSearch.busy && !NixSearch.error
            text: "No matches"
        }
    }

    // Detail of one package or option
    Item {
        id: det
        visible: tabs.current === "packages" && !!page.d
        y: header.height + 12
        width: parent.width
        height: parent.height - y
        readonly property var doc: page.d?.doc ?? {}
        readonly property bool isPkg: page.d?.kind === "package"
        readonly property var mine: NixSearch.installed.find(p => p.attr === page.d?.id)
        readonly property string attr: page.d?.id ?? ""
        readonly property var homepage: (doc.package_homepage ?? []).filter(u => /^https?:\/\//.test(u))

        Row {
            id: detailBar
            width: parent.width
            spacing: 12
            Pill { id: backPill; label: "← Back"; onClicked: page.back() }
            Value {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - backPill.width - verLabel.width - 24
                text: det.attr; font.pixelSize: Style.heading; font.weight: Font.DemiBold
            }
            Label { id: verLabel; anchors.verticalCenter: parent.verticalCenter; text: det.doc.package_pversion ?? "" }
        }

        Flickable {
            id: flick
            y: detailBar.height + 12
            width: parent.width
            height: parent.height - y - actions.height - 12
            clip: true
            contentHeight: detail.implicitHeight
            readonly property string shown: page.d?.key ?? ""
            onShownChanged: contentY = 0
            boundsBehavior: Flickable.StopAtBounds
            C.ScrollBar.vertical: Scroller {}

            Column {
                id: detail
                width: parent.width - 14
                spacing: 14

                Label {
                    visible: !!page.d?.loading || !!page.d?.error
                    text: page.d?.loading ? "Loading…" : page.d?.error ?? ""
                    color: page.d?.error ? Style.bad : Style.dim
                }

                Value {
                    width: parent.width; wrapMode: Text.Wrap
                    visible: text !== ""
                    text: det.isPkg ? det.doc.package_description ?? "" : Nix.plain(det.doc.option_description)
                }

                Section {
                    title: "Health"
                    visible: det.isPkg && !page.d?.loading && !page.d?.error
                    Facts {
                        readonly property var r: page.d?.repology
                        readonly property var c: page.d?.commit
                        readonly property string ver: det.doc.package_pversion ?? ""
                        readonly property string project: Nix.repologyName(det.attr, det.doc.package_pname ?? "")
                        readonly property string file: (det.doc.package_position ?? "").replace(/:\d+$/, "")
                        readonly property var maintainers: (det.doc.package_teams_set ?? []).map(t => t + " team").concat(det.doc.package_maintainers_set ?? [])
                        readonly property bool current: !!r && Nix.compareVersions(ver, r.newest) >= 0
                        rows: [
                            !det.mine ? { k: "Installed", v: "Not installed", color: Style.dim }
                                : det.mine.update ? { k: "Installed", v: det.mine.version + " installed, " + det.mine.latest + " on unstable · update the flake, then rebuild", color: Style.warn }
                                : { k: "Installed", v: det.mine.version + ", up to date with unstable", color: Style.ok },
                            {
                                k: "Upstream",
                                v: r === null || r === undefined ? "Checking Repology…"
                                    : !r ? "Not tracked on Repology"
                                    : current ? "Current: " + r.newest + " is the newest release"
                                    : "Behind: upstream released " + r.newest
                                      + (r.master && Nix.compareVersions(r.master, ver) > 0 ? ", already merged in nixpkgs master as " + r.master : ""),
                                color: !r ? Style.dim : current ? Style.ok : Style.warn,
                                url: project ? "https://repology.org/project/" + encodeURIComponent(project) + "/versions" : ""
                            },
                            {
                                k: "Last change",
                                v: c === null || c === undefined ? "Checking GitHub…"
                                    : !c ? "Unknown (GitHub allows 60 anonymous lookups an hour)"
                                    : Style.ago((Date.now() - c.date) / 1000) + " ago to " + c.file + ": " + c.message,
                                url: file ? "https://github.com/NixOS/nixpkgs/commits/master/" + encodeURI(file) : ""
                            },
                            { k: "Maintainers", v: maintainers.join(", ") || "Nobody maintains this package in nixpkgs", badge: maintainers.length ? "" : "UNMAINTAINED" }
                        ]
                    }
                }

                Facts {
                    visible: !page.d?.loading && !page.d?.error
                    rows: det.isPkg ? [
                        { k: "License", v: (det.doc.package_license_set ?? []).join(", ") },
                        { k: "Programs", v: (det.doc.package_programs ?? []).join("  ") },
                        { k: "Homepage", v: (det.doc.package_homepage ?? []).join("  "), url: det.homepage[0] ?? "" },
                        { k: "Outputs", v: (det.doc.package_outputs ?? []).join("  ") },
                        { k: "Source", v: det.doc.package_position ?? "", url: det.doc.package_position ? NixSearch.sourceUrl(det.doc) : "" }
                    ] : [
                        { k: "Type", v: det.doc.option_type ?? "" },
                        { k: "Default", v: det.doc.option_default ?? "" },
                        { k: "Example", v: det.doc.option_example ?? "" },
                        { k: "Declared in", v: det.doc.option_source ?? "", url: det.doc.option_source ? NixSearch.sourceUrl(det.doc) : "" }
                    ]
                }

                Value {
                    visible: det.isPkg && text !== ""
                    width: parent.width; wrapMode: Text.Wrap; color: Style.dim
                    text: (det.doc.package_longDescription ?? "").replace(/<[^>]*>/g, "").trim()
                }
            }
        }

        Column {
            id: actions
            anchors.bottom: parent.bottom
            width: parent.width
            spacing: 8
            Label { visible: NixSearch.notice !== ""; text: NixSearch.notice; width: parent.width }
            Flow {
                width: parent.width
                spacing: 8
                Pill { label: det.isPkg ? "Copy attr" : "Copy name"; onClicked: NixSearch.copy(det.attr) }
                Pill { visible: det.isPkg; label: "Copy nix-shell"; onClicked: NixSearch.copy("nix-shell -p " + det.attr) }
                Pill { visible: det.isPkg && Nix.validAttr(det.attr); label: "Try in terminal"; onClicked: NixSearch.tryIt(det.attr) }
                Pill { visible: det.homepage.length > 0; label: "Homepage"; onClicked: page.openUrl(det.homepage[0]) }
                Pill { visible: !!(det.doc.package_position || det.doc.option_source); label: "Source"; onClicked: page.openUrl(NixSearch.sourceUrl(det.doc)) }
                Pill {
                    visible: det.isPkg && Nix.validAttr(det.attr) && !NixSearch.installedAttrs[det.attr]
                    label: "Add to packages.nix"
                    onClicked: NixSearch.addToPackages(det.attr)
                }
            }
        }
    }

    // System: generations, flake inputs, garbage
    Column {
        visible: tabs.current === "system"
        y: header.height + 12
        width: parent.width
        spacing: 22
        Section {
            Row {
                spacing: 28
                Column { Label { text: "Generation" } Value { text: NixInfo.generation; font.pixelSize: 20 } }
                Column { Label { text: "Built" } Value { text: Style.ago((Date.now() - NixInfo.built) / 1000) + " ago"; font.pixelSize: 20 } }
                Column { Label { text: "Generations kept" } Value { text: NixInfo.generations; font.pixelSize: 20 } }
            }
            Pill { label: "Rebuild"; tip: "Run nixos-rebuild switch in a terminal"; onClicked: page.term("sudo nixos-rebuild switch --flake ~/dotfiles#$(hostname)") }
        }
        Section {
            title: "Flake inputs"
            Grid {
                columns: 2
                columnSpacing: 30
                rowSpacing: 6
                Repeater {
                    model: NixInfo.inputs
                    Row {
                        required property var modelData
                        spacing: 10
                        Value { width: 150; text: parent.modelData.name; font.pixelSize: Style.small }
                        Label { text: "updated " + Style.ago((Date.now() - parent.modelData.modified) / 1000) + " ago" }
                    }
                }
            }
            Pill { label: "Update flake"; tip: "Run nix flake update in a terminal"; onClicked: page.updateFlake() }
        }
        Section {
            title: "Garbage"
            Value {
                width: parent.width
                wrapMode: Text.Wrap
                text: NixInfo.calculating ? "Calculating…"
                    : NixInfo.garbageBytes < 0 ? "Not calculated yet."
                    : Style.bytes(NixInfo.garbageBytes) + " in " + NixInfo.garbagePaths + " unused store paths can be freed by nix-collect-garbage"
                      + " (checked " + Qt.formatTime(new Date(NixInfo.garbageAt), "HH:mm") + ")."
            }
            Label {
                width: parent.width; wrapMode: Text.Wrap
                text: "The other " + Math.max(0, NixInfo.generations - 1) + " generations keep more alive: sudo nix-collect-garbage -d also deletes them and frees more."
            }
            Row {
                spacing: 10
                Pill { label: NixInfo.calculating ? "Calculating…" : "Calculate"; onClicked: if (!NixInfo.calculating) NixInfo.calculate() }
                Pill { label: "Collect garbage"; tone: "bad"; tip: "Run sudo nix-collect-garbage -d in a terminal (deletes old generations)"; onClicked: page.term("sudo nix-collect-garbage -d") }
                Pill { label: "Copy command"; onClicked: NixSearch.copy("sudo nix-collect-garbage -d") }
            }
        }
    }
}
