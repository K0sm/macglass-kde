import QtQuick

// Material Symbols glyph by ligature name ("wifi", "volume_up"...). `fill` animates the FILL axis.
Text {
    property real fill: 0
    property int weight: 500
    renderType: Text.NativeRendering
    font.family: Theme.symbols
    font.pixelSize: Theme.icon
    font.variableAxes: ({ "FILL": fill, "wght": weight, "opsz": 24 })
    color: Theme.accent
    Behavior on fill { Fx {} }
    Behavior on color { FxColor {} }
}
