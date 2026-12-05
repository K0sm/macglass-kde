import QtQuick

// One character that rolls: the old value slides up and out, the new one rises from below.
Item {
    id: rd
    property string ch
    property alias font: cur.font
    property alias color: cur.color
    property string shown: ""
    implicitWidth: Math.max(cur.implicitWidth, prev.implicitWidth)
    implicitHeight: cur.implicitHeight
    width: implicitWidth
    height: implicitHeight
    clip: true

    VText { id: cur; text: rd.shown }
    VText { id: prev; font: cur.font; color: cur.color; opacity: 0 }
    Component.onCompleted: shown = ch
    onChChanged: {
        if (shown === ch) return;
        prev.text = shown;
        shown = ch;
        roll.restart();
    }
    ParallelAnimation {
        id: roll
        Spatial { target: cur; property: "y"; from: rd.height * 0.6; to: 0 }
        Fx { target: cur; property: "opacity"; from: 0; to: 1 }
        Spatial { target: prev; property: "y"; from: 0; to: -rd.height * 0.6 }
        Fx { target: prev; property: "opacity"; from: 1; to: 0 }
    }
}
