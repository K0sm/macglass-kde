import QtQuick

// Crisp UI text: native rendering + full hinting (Qt's default distance-field text looks blurry here).
Text {
    renderType: Text.NativeRendering
    font.hintingPreference: Font.PreferFullHinting
    font.family: Theme.ui
    font.pixelSize: Theme.fontBody
    font.features: { "tnum": 1 }
    color: Theme.text
}
