import QtQuick

ColorAnimation {
    duration: Theme.durBase
    easing.type: Easing.BezierSpline
    easing.bezierCurve: Theme.curveEffects
}
