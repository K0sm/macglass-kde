import QtQuick

// Shape/position motion on the expressive spatial curve (slight overshoot).
NumberAnimation {
    property bool fast: false
    duration: fast ? Theme.durSpatialFast : Theme.durSpatial
    easing.type: Easing.BezierSpline
    easing.bezierCurve: fast ? Theme.curveSpatialFast : Theme.curveSpatial
}
