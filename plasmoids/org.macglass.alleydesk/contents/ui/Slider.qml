import QtQuick

Item {
    id: s
    property real value: 0
    property bool muted: false
    property bool animate: true          // off when the owner already moves the value smoothly every frame
    readonly property real fraction: Math.max(0, Math.min(1, s.muted ? 0 : s.value))
    readonly property bool pressed: ma.pressed
    signal moved(real v)
    implicitWidth: 200
    implicitHeight: 22

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width; height: 5; radius: height / 2
        color: "#42ffffff"
    }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width * s.fraction; height: 5; radius: height / 2
        visible: width > 0
        color: s.muted ? Theme.dim : "#eeffffff"
        Behavior on width { enabled: s.animate && !ma.pressed; Spatial { fast: true } }
        Behavior on color { FxColor {} }
    }
    Rectangle {
        readonly property real d: ma.pressed ? 15 : ma.containsMouse ? 13 : 10
        x: Math.max(0, Math.min(parent.width - width, parent.width * s.fraction - width / 2))
        anchors.verticalCenter: parent.verticalCenter
        width: d; height: d; radius: d / 2
        color: "#f5ffffff"
        border.width: 1
        border.color: "#50ffffff"
        Behavior on width { Spatial { fast: true } }
        Behavior on height { Spatial { fast: true } }
        Behavior on x { enabled: s.animate && !ma.pressed; Spatial { fast: true } }
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: ev => s.moved(Math.max(0, Math.min(1, ev.x / width)))
        onPositionChanged: ev => { if (pressed) s.moved(Math.max(0, Math.min(1, ev.x / width))); }
        onWheel: ev => s.moved(Math.max(0, Math.min(1, s.value + (ev.angleDelta.y > 0 ? 0.05 : -0.05))))
    }
}
