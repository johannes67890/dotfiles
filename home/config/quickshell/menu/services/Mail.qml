pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Inbox mail from Thunderbird's local cache (quickshell-mail, from quickshell.nix). Thunderbird only syncs while
// it runs, so sync() starts it headless until the inboxes stop changing (a few seconds) when it isn't open.
Singleton {
    id: root
    property var accounts: []   // [{ name, synced, unread }]
    property var messages: []   // newest first: [{ account, from, subject, date, unread, id }]
    property real updated: 0
    readonly property bool syncing: syncer.running
    property var detail: null    // the message being read: { from, to, cc, date, subject, body, attachments } or { error }
    readonly property int unread: accounts.reduce((n, a) => n + a.unread, 0)

    Process {
        id: reader
        command: ["quickshell-mail"]
        stdout: StdioCollector {
            onStreamFinished: { try { const d = JSON.parse(text); root.accounts = d.accounts; root.messages = d.messages; root.updated = Date.now() } catch (e) {} }
        }
    }
    function refresh(force) { if (!reader.running && (force || Date.now() - updated > 30000)) reader.running = true }

    // Headless Thunderbird (it checks every account at startup); quickshell-mail stops it once the inboxes are
    // quiet, and also when this process is stopped.
    Process {
        id: syncer
        command: ["quickshell-mail", "--sync"]
        onExited: root.refresh(true)
    }

    // One message as plain text (HTML converted, so nothing in it is ever loaded). One read at a time; a mail
    // picked while another is loading is read next, and only the wanted mail's result is shown.
    property var want: null
    // The next read starts only once this one has both exited and delivered its output (either can come first).
    Process {
        id: bodyReader
        property string forId: ""
        property bool delivered: true
        onExited: root.next()
        stdout: StdioCollector {
            onStreamFinished: {
                bodyReader.delivered = true
                const id = bodyReader.forId
                if (root.want?.id === id && root.detail) // still the wanted mail, and the reader is open
                    try { root.detail = Object.assign({ id: id }, JSON.parse(text)) } catch (e) { root.detail = { id: id, error: "Could not read this mail." } }
                root.next()
            }
        }
    }
    function next() { if (!bodyReader.running && bodyReader.delivered && want && want.id !== bodyReader.forId) readWanted() }
    function readWanted() {
        bodyReader.delivered = false
        bodyReader.forId = want.id
        bodyReader.command = ["quickshell-mail", "--body", want.account, want.id]
        bodyReader.running = true
    }
    function read(m) {
        want = m
        detail = { loading: true, id: m.id, subject: m.subject, from: m.from }
        if (!bodyReader.running && bodyReader.delivered) readWanted()
    }
    function sync() { if (!syncer.running) syncer.running = true }

    // Opens a mail (or just Thunderbird). A headless sync is stopped first: Thunderbird would otherwise hand
    // the request to that windowless instance.
    function open(id) {
        if (syncer.running) syncer.signal(15)
        Quickshell.execDetached(["sh", "-c", "while pgrep -x 'thunderbird|\\.thunderbird-wr.*' >/dev/null && [ \"$1\" = wait ]; do sleep 0.5; done; shift; exec thunderbird \"$@\"",
            "_", syncer.running ? "wait" : "go"].concat(id ? ["mid:" + id] : []))
    }
}
