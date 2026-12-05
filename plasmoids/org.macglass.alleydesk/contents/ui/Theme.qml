pragma Singleton
import QtQuick

// The alley palette and motion tokens (same values as ~/.config/quickshell/alley/Theme.qml).
QtObject {
    readonly property color accent: "#eef1f3"
    readonly property color accentLight: "#ffffff"
    readonly property color ink: "#090a0b"
    readonly property color ember: "#e0574c"
    readonly property color text: "#eceff1"
    readonly property color value: "#c6cacd"
    readonly property color secondary: "#8a8f94"
    readonly property color dim: "#5a5f64"
    readonly property color surfaceHi: Qt.rgba(236 / 255, 240 / 255, 243 / 255, 0.12)
    function bone(a) { return Qt.rgba(236 / 255, 240 / 255, 243 / 255, a); }
    readonly property string ui: "Adwaita Sans"
    readonly property string display: "Adwaita Sans"
    readonly property string symbols: "Material Symbols Rounded"
    readonly property int fontBody: 14
    readonly property int icon: 20
    readonly property var curveSpatial: [0.3, 1.08, 0.3, 1, 1, 1]
    readonly property var curveSpatialFast: [0.32, 1.25, 0.3, 1, 1, 1]
    readonly property var curveEffects: [0.34, 0.8, 0.34, 1, 1, 1]
    readonly property int durBase: 200
    readonly property int durSpatialFast: 300
    readonly property int durSpatial: 460
}
