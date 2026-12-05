pragma Singleton
import QtQuick
import org.kde.plasma.private.mpris as Mpris

// Stand-in for the alley shell's Media service on Plasma's own MPRIS model (the one the media controller uses):
// the current player, its track and controls, with the shell's API (player.position/length in seconds).
Item {
    id: root
    Mpris.Mpris2Model { id: mpris }
    readonly property var c: mpris.currentPlayer
    readonly property bool hasPlayer: c !== null && c !== undefined
    readonly property bool playing: hasPlayer && c.playbackStatus === Mpris.PlaybackStatus.Playing
    readonly property string title: hasPlayer ? (c.track || "") : ""
    readonly property string artist: hasPlayer ? (c.artist || "") : ""
    readonly property real progress: player && player.length > 0 ? player.position / player.length : 0
    // the shell's player API, in seconds
    readonly property QtObject player: hasPlayer ? wrap : null
    QtObject {
        id: wrap
        readonly property string trackArtUrl: root.hasPlayer ? (root.c.artUrl || "") : ""
        readonly property real length: root.hasPlayer ? (root.c.length || 0) / 1e6 : 0
        property real position: root.hasPlayer ? (root.c.position || 0) / 1e6 : 0
        readonly property bool canSeek: root.hasPlayer && root.c.canSeek === true
        function previous() { root.c.Previous(); }
        function next() { root.c.Next(); }
        function togglePlaying() { root.c.PlayPause(); }
        function pollPosition() { if (root.hasPlayer) root.c.updatePosition(); }   // (the shell called it positionChanged)
        // a seek from the progress bar: send it, then follow the player again
        onPositionChanged: if (root.hasPlayer && Math.abs(position * 1e6 - root.c.position) > 1e6) {
            root.c.position = position * 1e6;
            Qt.callLater(() => wrap.position = Qt.binding(() => root.hasPlayer ? (root.c.position || 0) / 1e6 : 0));
        }
    }
    function fmt(s) { s = Math.max(0, Math.floor(s || 0)); return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0"); }
}
