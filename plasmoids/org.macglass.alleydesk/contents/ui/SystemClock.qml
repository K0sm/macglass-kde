import QtQuick

// Stand-in for Quickshell's SystemClock: `date` ticks on whole seconds/minutes.
Item {
    id: clk
    enum Precision { Hours, Minutes, Seconds }
    property int precision: SystemClock.Minutes
    property var date: new Date()
    Timer {
        running: true; repeat: true; triggeredOnStart: true
        interval: clk.precision === SystemClock.Seconds ? 1000 - (Date.now() % 1000) + 5 : 60000 - (Date.now() % 60000) + 5
        onTriggered: { clk.date = new Date(); interval = clk.precision === SystemClock.Seconds ? 1000 - (Date.now() % 1000) + 5 : 60000 - (Date.now() % 60000) + 5; }
    }
}
