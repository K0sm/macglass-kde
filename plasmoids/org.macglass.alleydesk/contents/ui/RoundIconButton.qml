import QtQuick

// Pulsante circolare in vetro: i secondari sono dischi traslucidi, il principale è un disco bianco pieno.
Item {
    id: rb
    property string glyph
    property bool primary: false
    property int size: 40
    signal clicked
    implicitWidth: size
    implicitHeight: size

    Rectangle {
        anchors.centerIn: parent
        width: rb.size; height: rb.size
        radius: rb.size / 2
        color: rb.primary ? (h.hovered ? "#ffffff" : "#ebffffff") : (h.hovered ? "#33ffffff" : "#17ffffff")
        border.width: rb.primary ? 0 : 1
        border.color: "#1affffff"
        scale: tap.pressed ? 0.9 : 1
        Behavior on scale { Spatial { fast: true } }
        Behavior on color { FxColor {} }
    }
    // cambio icona (play/pausa): la nuova compare con una piccola dissolvenza in scala
    onGlyphChanged: glyphSwap.restart()
    ParallelAnimation {
        id: glyphSwap
        NumberAnimation { target: icon; property: "scale"; from: 0.55; to: 1; duration: 300; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
        NumberAnimation { target: icon; property: "opacity"; from: 0; to: 1; duration: 200; easing.type: Easing.OutCubic }
    }
    Sym {
        id: icon
        anchors.centerIn: parent
        text: rb.glyph
        fill: 1
        font.pixelSize: rb.size * 0.52
        color: rb.primary ? "#e6000000" : Theme.text
    }
    HoverHandler { id: h; cursorShape: Qt.PointingHandCursor }
    TapHandler { id: tap; gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: rb.clicked() }
}
