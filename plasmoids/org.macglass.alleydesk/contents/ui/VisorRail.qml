pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: rail
    required property date clockTime
    property real unit: 1
    property bool motion: true
    property real music: 0
    implicitHeight: 26 * unit

    property real phase: 0
    property real fade: 1
    property double lastMinute: -1

    function sync() {
        const t = clockTime.getTime();
        if (!Number.isFinite(t)) return;
        const minute = Math.floor(t / 60000), elapsed = t - minute * 60000;
        const turned = lastMinute >= 0 && minute === lastMinute + 1;
        lastMinute = minute;
        if (turned && motion) { retract.restart(); return; }
        if (retract.running) return;
        grow(elapsed);
    }
    // continuous growth follows the owner's beat (Desktop.qml) instead of its own animation: a free-running
    // NumberAnimation redrew the whole desktop window at the monitor's 165 Hz
    property int beat: 0
    onBeatChanged: if (motion && !retract.running) { const t = Date.now(); phase = (t - Math.floor(t / 60000) * 60000) / 60000; }
    function grow(elapsed) {
        phase = elapsed / 60000;
    }
    Component.onCompleted: sync()
    onClockTimeChanged: sync()
    onMotionChanged: sync()
    SequentialAnimation {
        id: retract
        ParallelAnimation {
            NumberAnimation { target: rail; property: "phase"; to: 0; duration: 520; easing.type: Easing.InOutCubic }
            NumberAnimation { target: rail; property: "fade"; to: 0.25; duration: 520 }
        }
        NumberAnimation { target: rail; property: "fade"; to: 1; duration: 260 }
        ScriptAction { script: { const t = rail.clockTime.getTime(); rail.grow(t - Math.floor(t / 60000) * 60000); } }
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 5 * rail.unit
        radius: height / 2
        color: "#36ffffff"
        border.width: 1
        border.color: "#20ffffff"
    }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: rail.width * Math.max(0, Math.min(1, rail.phase))
        height: 5 * rail.unit
        radius: height / 2
        opacity: rail.fade
        visible: width > 0
        gradient: Gradient {
            GradientStop { position: 0; color: "#f8ffffff" }
            GradientStop { position: 1; color: "#c5e3ebf2" }
        }
    }
}
