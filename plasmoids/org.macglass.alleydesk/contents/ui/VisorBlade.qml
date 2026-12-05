import QtQuick
import QtQuick.Shapes

// A blade of light cut like the character's visor slit: a thin parallelogram (both ends slanted), dim at
// the tail and white at the head, with a soft halo, plus a faint mirrored copy below like a light on
// wet asphalt. The scene's only real light, reused as the widget's signature.
Item {
    id: b
    property real core: 3                     // thickness of the bright core
    property real intensity: 1                // halo strength (music may push it a little)
    property bool reflection: true
    readonly property real slant: core * 2.2
    implicitHeight: core

    component Para: Shape {
        id: para
        property real t: 3                    // thickness
        property real sl: 6                   // slant
        property color tail: "white"
        property color head: "white"
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: t
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"
            fillGradient: LinearGradient {
                x1: 0; y1: 0; x2: para.width; y2: 0
                GradientStop { position: 0.0; color: para.tail }
                GradientStop { position: 1.0; color: para.head }
            }
            startX: para.sl; startY: 0
            PathLine { x: para.width; y: 0 }
            PathLine { x: Math.max(0, para.width - para.sl); y: para.t }
            PathLine { x: 0; y: para.t }
            PathLine { x: para.sl; y: 0 }
        }
    }

    // halo: two wider, fainter cuts of the same shape
    Para { t: b.core * 5; sl: b.slant * 2.2; tail: Theme.bone(0.0); head: Theme.bone(0.08 * b.intensity) }
    Para { t: b.core * 2.6; sl: b.slant * 1.4; tail: Theme.bone(0.02); head: Theme.bone(0.20 * b.intensity) }
    // core
    Para { t: b.core; sl: b.slant; tail: Theme.bone(0.35); head: "#ffffff" }
    // reflection on the wet street: mirrored below, faint, fading downward
    Item {
        visible: b.reflection
        y: b.height / 2 + b.core * 2.2
        width: parent.width
        height: b.core * 3
        opacity: 0.22 * Math.min(1, b.intensity)
        Para { t: b.core * 2.2; sl: -b.slant; tail: Theme.bone(0.0); head: Theme.bone(0.7) }
    }
}
