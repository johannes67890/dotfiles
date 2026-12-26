import QtQuick
import QtQuick.Controls.Basic as C
import qs
import qs.components
import qs.services

// Mail from Thunderbird: what it has synced, newest first.
Item {
    id: page
    Component.onCompleted: { Mail.detail = null; if (Menu.mailId) openPending(false); Mail.refresh(true) }
    readonly property bool reading: Mail.detail !== null
    property string account: "" // "" = all accounts
    function back() { if (!reading) return false; Mail.detail = null; return true }
    Timer { interval: 60000; running: true; repeat: true; onTriggered: Mail.refresh(true) }

    // A mail Home asked for (Menu.mailId): open it once it's in the list; giveUp drops it after a fresh list lacks it.
    function openPending(giveUp) {
        const m = Mail.messages.find(m => m.id === Menu.mailId)
        if (m) Mail.read(m)
        if (m || giveUp) Menu.mailId = ""
    }
    Connections { target: Mail; function onMessagesChanged() { if (Menu.mailId) page.openPending(true) } }
    Connections { target: Menu; function onMailIdChanged() { if (Menu.mailId) { page.openPending(false); Mail.refresh(true) } } }

    function when(t) {
        const d = new Date(t * 1000), now = new Date()
        if (d.toDateString() === now.toDateString()) return Qt.formatTime(d, "HH:mm")
        return Qt.formatDate(d, d.getFullYear() === now.getFullYear() ? "d MMM" : "d MMM yyyy")
    }

    Row {
        id: header
        width: parent.width
        spacing: 12
        Title { text: "Mail"; anchors.verticalCenter: parent.verticalCenter }
        Clickable {
            visible: Mail.unread > 0
            anchors.verticalCenter: parent.verticalCenter
            width: unreadText.implicitWidth + 16; height: 26; radius: 6
            tip: "Show unread mail"
            onClicked: { page.back(); filter.current = "unread" }
            Label { id: unreadText; anchors.centerIn: parent; text: Mail.unread + " unread"; color: Style.accent }
        }
        Item { width: parent.width - x - actions.width - parent.spacing; height: 1 }
        Row {
            id: actions
            spacing: 8
            anchors.verticalCenter: parent.verticalCenter
            Label { visible: Mail.syncing; text: "Syncing…"; anchors.verticalCenter: parent.verticalCenter }
            // refresh: let Thunderbird fetch new mail without opening a window
            IconButton { size: 32; code: 0xF0450; active: Mail.syncing; tip: "Check for new mail"; onClicked: Mail.sync() }
            Pill { label: "Open Thunderbird"; onClicked: { Mail.open(""); Menu.showing = false } }
        }
    }

    Flow {
        id: filters
        visible: !page.reading
        y: header.height + 12
        width: parent.width
        spacing: 8
        Tabs { id: filter; model: [{ id: "all", label: "All" }, { id: "unread", label: "Unread" }] }
        Repeater {
            // account chips only help with more than one account
            model: Mail.accounts.length > 1 ? [{ name: "", unread: 0 }].concat(Mail.accounts) : []
            Pill {
                required property var modelData
                label: modelData.name ? modelData.name + (modelData.unread ? " · " + modelData.unread : "") : "All accounts"
                tip: modelData.name ? "Synced " + Style.ago(Date.now() / 1000 - modelData.synced) + " ago" : ""
                active: page.account === modelData.name
                onClicked: page.account = modelData.name
            }
        }
    }

    ListView {
        id: list
        visible: !page.reading
        y: filters.y + filters.height + 10
        width: parent.width
        height: parent.height - y
        clip: true
        spacing: 2
        model: Mail.messages.filter(m => (filter.current !== "unread" || m.unread) && (!page.account || m.account === page.account))
        C.ScrollBar.vertical: Scroller {}
        delegate: Clickable {
            id: row
            required property var modelData
            width: ListView.view.width - 14; height: 46; radius: 8
            onClicked: Mail.read(modelData)
            Rectangle {
                visible: row.modelData.unread
                x: 10; anchors.verticalCenter: parent.verticalCenter
                width: 8; height: 8; radius: 4
                color: Style.accent
            }
            Value { x: 28; y: 6; width: parent.width - 28 - 150; text: row.modelData.from; font.bold: row.modelData.unread }
            Value {
                x: 28; y: 25; width: parent.width - 28 - 150
                text: row.modelData.subject; font.pixelSize: Style.small
                color: row.modelData.unread ? Style.fg : Style.dim
            }
            Label { anchors.right: parent.right; anchors.rightMargin: 12; y: 8; text: page.when(row.modelData.date) }
            Label { anchors.right: parent.right; anchors.rightMargin: 12; y: 27; width: 130; horizontalAlignment: Text.AlignRight; text: row.modelData.account; font.pixelSize: Style.tiny }
        }
    }
    Label {
        anchors.centerIn: list
        visible: !page.reading && Mail.updated > 0 && list.count === 0
        text: filter.current === "unread" ? "No unread mail" : "No mail in Thunderbird's cache, press refresh"
    }

    // reader: one mail as plain text
    Item {
        id: reader
        visible: page.reading
        y: header.height + 12
        width: parent.width
        height: parent.height - y
        readonly property var d: Mail.detail ?? {}

        Row {
            id: readerBar
            spacing: 8
            Pill { label: "← Back"; onClicked: page.back() }
            Pill {
                visible: !!Mail.detail && !Mail.detail.error
                label: "Open in Thunderbird"
                onClicked: { Mail.open(Mail.detail.id); Menu.showing = false }
            }
        }
        Column {
            id: meta
            y: readerBar.height + 14
            width: parent.width
            spacing: 2
            Value {
                x: 8; width: parent.width - 16; bottomPadding: 6
                text: reader.d.subject || ""
                font.pixelSize: Style.heading; font.weight: Font.DemiBold
                wrapMode: Text.Wrap; maximumLineCount: 2
            }
            CopyRow { key: "From"; value: reader.d.from || ""; copy: value.match(/<([^<>]+)>\s*$/)?.[1] ?? value.trim() }
            CopyRow { key: "To"; value: reader.d.to || "" }
            CopyRow { key: "Cc"; value: reader.d.cc || "" }
            CopyRow { key: "Date"; value: reader.d.date || "" }
            CopyRow { key: "Attachments"; value: (reader.d.attachments ?? []).join(", ") }
        }
        Rectangle {
            y: meta.y + meta.height + 10
            width: parent.width
            height: parent.height - y
            radius: 10
            color: Style.surface
            Flickable {
                id: scroller
                anchors.fill: parent
                anchors.margins: 14
                clip: true
                contentHeight: bodyText.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                C.ScrollBar.vertical: Scroller {}
                TextEdit {
                    id: bodyText
                    width: scroller.width - 12
                    readOnly: true
                    selectByMouse: true
                    wrapMode: TextEdit.Wrap
                    textFormat: TextEdit.PlainText // never rich text: nothing in a mail gets loaded
                    color: Style.fg
                    selectionColor: Qt.alpha(Style.accent, 0.4)
                    font.family: Style.font
                    font.pixelSize: Style.body
                    text: reader.d.loading ? "Loading…" : reader.d.error ? reader.d.error : (reader.d.body || "(no text in this mail)")
                }
            }
        }
    }
}
