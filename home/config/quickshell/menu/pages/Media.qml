import QtQuick
import Quickshell.Services.Mpris
import Quickshell.Widgets
import qs
import qs.components
import qs.services

// Centered player; controls use the same glyphs as the Spotify "text" theme.
Item {
    id: page
    readonly property var p: Media.player

    Title { text: "Media" }
    // player picker, only when there is a choice
    Row {
        visible: Mpris.players.values.length > 1
        anchors.right: parent.right
        spacing: 6
        Repeater {
            model: Mpris.players.values
            Pill {
                required property var modelData
                label: modelData.identity
                active: modelData === page.p
                tip: "Control " + modelData.identity
                onClicked: Media.chosen = modelData
            }
        }
    }
    Label { anchors.centerIn: parent; visible: !page.p; text: "Nothing is playing" }

    Column {
        visible: !!page.p
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 20 // clear of the header
        width: 460
        spacing: 12

        Clickable {
            width: parent.width; height: info.implicitHeight + 20; radius: 12
            focusable: page.p?.canRaise ?? false
            tip: page.p?.canRaise ? "Show player window" : ""
            onClicked: if (page.p.canRaise) page.p.raise()
            Column {
                id: info
                y: 10; width: parent.width
                spacing: 8
                ClippingRectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 220; height: 220; radius: 10
                    color: Style.surface
                    Image { anchors.fill: parent; source: page.p?.trackArtUrl ?? ""; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(440, 440) }
                }
                Value {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: page.p?.trackTitle || "—"
                    font.pixelSize: 18
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                }
                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: [page.p?.trackArtist, page.p?.trackAlbum].filter(s => s).join(" · ")
                }
            }
        }

        Column {
            visible: page.p?.lengthSupported ?? false
            width: parent.width
            spacing: 2
            Slider {
                visible: page.p?.canSeek ?? false
                width: parent.width
                value: page.p && page.p.length > 0 ? Math.min(1, page.p.position / page.p.length) : 0
                onMoved: v => page.p.position = v * page.p.length
            }
            Item {
                width: parent.width; height: 16
                Label { text: Media.time(page.p?.position ?? 0) }
                Label { anchors.right: parent.right; text: Media.time(page.p?.length ?? 0) }
            }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 14
            GlyphButton {
                glyph: "⇄"
                tip: "Shuffle"
                visible: page.p?.shuffleSupported ?? false
                active: page.p?.shuffle ?? false
                onClicked: page.p.shuffle = !page.p.shuffle
            }
            GlyphButton { glyph: "◁"; tip: "Previous"; enabled: page.p?.canGoPrevious ?? false; onClicked: page.p.previous() }
            GlyphButton {
                glyph: page.p?.isPlaying ? "❚❚" : "▶"; size: 28
                tip: page.p?.isPlaying ? "Pause" : "Play"
                enabled: page.p?.canTogglePlaying ?? false
                onClicked: page.p.togglePlaying()
            }
            GlyphButton { glyph: "▷"; tip: "Next"; enabled: page.p?.canGoNext ?? false; onClicked: page.p.next() }
            GlyphButton {
                // off -> playlist -> track
                glyph: page.p?.loopState === MprisLoopState.Track ? "↻1" : "↻"
                tip: page.p?.loopState === MprisLoopState.Track ? "Repeat track" : page.p?.loopState === MprisLoopState.Playlist ? "Repeat playlist" : "Repeat off"
                visible: page.p?.loopSupported ?? false
                active: (page.p?.loopState ?? MprisLoopState.None) !== MprisLoopState.None
                onClicked: page.p.loopState = page.p.loopState === MprisLoopState.None ? MprisLoopState.Playlist
                    : page.p.loopState === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None
            }
        }

        Row {
            visible: page.p?.volumeSupported ?? false
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 10
            Icon { anchors.verticalCenter: parent.verticalCenter; code: 0xF057E; color: Style.dim }
            Slider {
                width: 220
                anchors.verticalCenter: parent.verticalCenter
                value: page.p?.volume ?? 0
                onMoved: v => page.p.volume = v
            }
        }
    }
}
