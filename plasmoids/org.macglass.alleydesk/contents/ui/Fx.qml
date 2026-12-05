import QtQuick

// Opacity/effect motion: expressive effects curve, no overshoot.
NumberAnimation {
    duration: Theme.durBase
    easing.type: Easing.BezierSpline
    easing.bezierCurve: Theme.curveEffects
}
