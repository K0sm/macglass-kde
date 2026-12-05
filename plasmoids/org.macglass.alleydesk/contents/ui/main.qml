import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import QtQuick.Window
import QtQuick.Effects
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as P5Support

// Colonna desktop Alley: orologio, meteo, agenda ICS, statistiche e riproduzione.
// Il codice della colonna proviene da Desktop.qml; Theme/Weather/SysStats/Media/SystemClock
// sono controparti per Plasma con la stessa API (qmldir in questa cartella).
PlasmoidItem {
    id: desk
    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: "NoBackground"
    readonly property real u: Math.min(1, Math.max(0.6, Screen.height / 1440))
    readonly property real pad: 32 * u
    readonly property bool covered: false
    property real lightning: 0
    property real kick: 0                      // (the shell fed the scene kicks to the seconds blade)
    property int beat: 0
    Timer { interval: 50; running: true; repeat: true; onTriggered: desk.beat++ }     // eases the gauges
    readonly property bool canSeek: Media.hasPlayer && Media.player.canSeek && Media.player.length > 0
    SystemClock { id: clock; precision: SystemClock.Seconds }
    readonly property var systemLocale: Qt.locale()
    readonly property int code: Weather.weatherCode
    readonly property bool raining: (code >= 51 && code <= 67) || (code >= 80 && code <= 82) || code >= 95
    function glyph(c, day) {
        if (c === 0) return day ? "sunny" : "clear_night";
        if (c === 1 || c === 2) return day ? "partly_cloudy_day" : "partly_cloudy_night";
        if (c === 3) return "cloud";
        if (c === 45 || c === 48) return "foggy";
        if ((c >= 51 && c <= 67) || (c >= 80 && c <= 82)) return "rainy";
        if ((c >= 71 && c <= 77) || c === 85 || c === 86) return "weather_snowy";
        if (c >= 95) return "thunderstorm";
        return "cloud";
    }
    P5Support.DataSource { id: sysmon; engine: "executable"; onNewData: source => disconnectSource(source) }

    // orologio di riproduzione: avanza da solo a ogni fotogramma; la posizione vera del lettore lo corregge
    // accelerando o rallentando un poco (mai all'indietro), e solo i salti grandi (ricerca, nuovo brano) scorrono
    property real playPos: 0
    property real playErr: 0
    property bool scrubbing: false
    readonly property real playLen: Media.player ? Media.player.length : 0
    readonly property real playProg: playLen > 0 ? Math.max(0, Math.min(1, playPos / playLen)) : 0
    FrameAnimation {
        running: Media.playing && !desk.scrubbing && !playGlide.running && desk.playLen > 0
        onTriggered: {
            const dt = Math.min(frameTime, 0.1);
            const fix = Math.max(-0.5 * dt, Math.min(dt, desk.playErr * 2 * dt));
            desk.playErr -= fix;
            desk.playPos = Math.min(desk.playLen, desk.playPos + dt + fix);
        }
    }
    NumberAnimation { id: playGlide; target: desk; property: "playPos"; duration: 450; easing.type: Easing.OutCubic }
    function glideTo(target) {
        playErr = 0;
        playGlide.stop();
        // durante la scorrimento il brano va avanti: si punta dove sarà alla fine
        playGlide.to = Math.max(0, Math.min(playLen, target + (Media.playing ? playGlide.duration / 1000 : 0)));
        playGlide.start();
    }
    function syncPlayback() {
        if (!Media.player || scrubbing) return;
        const err = Media.player.position - playPos;
        if (Math.abs(err) > 1.5 || (!Media.playing && Math.abs(err) > 0.05)) glideTo(Media.player.position);
        else playErr = err;
    }
    Connections {
        target: Media.player
        ignoreUnknownSignals: true
        function onPositionChanged() { desk.syncPlayback(); }
    }
    Connections {
        target: Media
        function onPlayingChanged() { if (Media.player) Media.player.pollPosition(); }
        function onTitleChanged() { trackSettle.restart(); }
        function onArtistChanged() { trackSettle.restart(); }
    }

    // brano mostrato: i metadati MPRIS arrivano a pezzi, quindi si aspetta che si stabilizzino e che la copertina
    // sia caricata; poi copertina, titolo e artista cambiano insieme con un'unica dissolvenza
    property string shownTitle: ""
    property string shownArtist: ""
    property string shownArt: ""
    readonly property string pendingArt: Media.player ? Media.player.trackArtUrl : ""
    signal trackReady
    onPendingArtChanged: trackSettle.restart()
    Timer { id: trackSettle; interval: 180; onTriggered: desk.commitTrack(false) }
    Timer { id: artTimeout; interval: 1200; onTriggered: desk.commitTrack(true) }
    Image {
        id: artPreload
        visible: false
        source: desk.pendingArt
        sourceSize: Qt.size(256, 256)
        asynchronous: true
        onStatusChanged: if (status !== Image.Loading && artTimeout.running) desk.commitTrack(true)
    }
    function commitTrack(force) {
        if (!force && artPreload.status === Image.Loading) { artTimeout.restart(); return; }
        artTimeout.stop();
        if (Media.title === shownTitle && Media.artist === shownArtist && pendingArt === shownArt) return;
        trackReady();
    }
    function applyTrack() {
        shownTitle = Media.title;
        shownArtist = Media.artist;
        shownArt = pendingArt;
    }
    Component.onCompleted: applyTrack()

    // colori di sistema in stile Apple (modalità scura)
    readonly property color appleBlue: "#0a84ff"
    readonly property color applePurple: "#bf5af2"
    readonly property color appleGreen: "#30d158"
    readonly property color appleOrange: "#ff9f0a"
    readonly property color appleRed: "#ff453a"
    readonly property color labelSecondary: "#b3ffffff"
    readonly property color labelTertiary: "#8cffffff"
    readonly property real tileRadius: 26 * u
    // elemento dello sfondo esposto da Plasma: permette una sfocatura reale sotto le piastre
    // impostazioni del widget (città e calendario), scritte anche dall'installer MacGlass
    readonly property string cityName: Plasmoid.configuration.cityName || "Weather"
    readonly property bool showCalendar: Plasmoid.configuration.showCalendar
    readonly property int calendarDays: Math.max(1, Plasmoid.configuration.calendarDays || 7)
    Binding { target: Weather; property: "latitude"; value: Plasmoid.configuration.latitude }
    Binding { target: Weather; property: "longitude"; value: Plasmoid.configuration.longitude }
    readonly property var wallpaperItem: Plasmoid.containment ? Plasmoid.containment.wallpaperGraphicsObject : null
    readonly property bool frosted: !!wallpaperItem

    component Card: Item {
        id: card
        property real shownT: 0
        opacity: shownT
        transform: Translate { y: (1 - card.shownT) * 26 * desk.u }
        Timer { running: true; interval: 900; onTriggered: enter.start() }
        NumberAnimation { id: enter; target: card; property: "shownT"; to: 1; duration: 640; easing.type: Easing.OutCubic }
    }

    // intestazione di sezione: icona e titolo, senza linee
    component SectionHeader: Row {
        id: hdr
        required property string label
        property string icon: ""
        spacing: 7 * desk.u
        Sym { visible: hdr.icon !== ""; anchors.verticalCenter: parent.verticalCenter; text: hdr.icon; fill: 1; font.pixelSize: 17 * desk.u; color: desk.labelSecondary }
        VText { anchors.verticalCenter: parent.verticalCenter; text: hdr.label; font.pixelSize: 15 * desk.u; font.weight: Font.DemiBold; color: desk.labelSecondary }
    }

    // piastra in vetro liquido: velatura, lucentezza verticale e bordo luminoso che segue gli angoli
    component GlassTile: Item {
        id: tile
        default property alias content: inner.data
        property real padding: 22 * desk.u
        property alias spacing: inner.spacing
        width: parent ? parent.width : 0
        height: inner.implicitHeight + 2 * padding
        Rectangle {
            anchors.fill: parent
            radius: desk.tileRadius
            color: desk.frosted ? "#260a0c10" : "#7a14171c"
        }
        Rectangle {
            anchors.fill: parent
            radius: desk.tileRadius
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#26ffffff" }
                GradientStop { position: 0.4; color: "#08ffffff" }
                GradientStop { position: 1.0; color: "#12ffffff" }
            }
        }
        // bordo luminoso: il gradiente viene ritagliato sulla sola cornice arrotondata
        Rectangle {
            anchors.fill: parent
            radius: desk.tileRadius
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#5cffffff" }
                GradientStop { position: 0.3; color: "#17ffffff" }
                GradientStop { position: 0.75; color: "#0bffffff" }
                GradientStop { position: 1.0; color: "#24ffffff" }
            }
            layer.enabled: true
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: rimMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }
        }
        Rectangle {
            id: rimMask
            anchors.fill: parent
            visible: false
            layer.enabled: true
            radius: desk.tileRadius
            color: "transparent"
            border.width: 1
            border.color: "#ffffff"
        }
        Column {
            id: inner
            x: tile.padding
            y: tile.padding
            width: tile.width - 2 * tile.padding
            spacing: 12 * desk.u
        }
    }

    // capsula in vetro per informazioni brevi o azioni
    component Chip: Rectangle {
        id: chip
        default property alias content: chipRow.data
        property bool clickable: false
        signal clicked
        height: 30 * desk.u
        width: chipRow.implicitWidth + 24 * desk.u
        radius: height / 2
        color: chip.clickable && chipHover.hovered ? "#33ffffff" : "#17ffffff"
        border.width: 1
        border.color: "#17ffffff"
        Behavior on color { ColorAnimation { duration: 150 } }
        Row { id: chipRow; anchors.centerIn: parent; spacing: 6 * desk.u }
        HoverHandler { id: chipHover; enabled: chip.clickable; cursorShape: Qt.PointingHandCursor }
        TapHandler { enabled: chip.clickable; onTapped: chip.clicked() }
    }

    // anello di attività in stile Apple: traccia tenue, arco colorato con estremità arrotondate
    component Ring: Column {
        id: g
        required property string label
        required property string value
        required property real level
        required property color tint
        property string sub: ""
        spacing: 8 * desk.u
        readonly property real size: 92 * desk.u
        readonly property real stroke: 8 * desk.u
        readonly property real target: Math.max(0, Math.min(1, isNaN(level) ? 0 : level)) * 360
        property real sweep: target
        Connections {
            target: desk
            function onBeatChanged() {
                const d = g.target - g.sweep;
                if (Math.abs(d) > 0.05) g.sweep += d * 0.14;
                else if (d !== 0) g.sweep = g.target;
            }
        }
        Item {
            width: g.size; height: g.size
            anchors.horizontalCenter: parent.horizontalCenter
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: "transparent"; strokeColor: Qt.rgba(g.tint.r, g.tint.g, g.tint.b, 0.22); strokeWidth: g.stroke
                    PathAngleArc { centerX: g.size / 2; centerY: g.size / 2; radiusX: (g.size - g.stroke) / 2; radiusY: radiusX; startAngle: 0; sweepAngle: 360 }
                }
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: g.level > 0.85 ? desk.appleRed : g.tint
                    strokeWidth: g.stroke
                    capStyle: ShapePath.RoundCap
                    PathAngleArc { centerX: g.size / 2; centerY: g.size / 2; radiusX: (g.size - g.stroke) / 2; radiusY: radiusX; startAngle: -90; sweepAngle: Math.max(0.1, g.sweep) }
                }
            }
            Column {
                anchors.centerIn: parent
                VText { anchors.horizontalCenter: parent.horizontalCenter; text: g.value; font.pixelSize: 20 * desk.u; font.weight: Font.DemiBold; color: Theme.text }
                VText { visible: g.sub !== ""; anchors.horizontalCenter: parent.horizontalCenter; text: g.sub; font.pixelSize: 11 * desk.u; color: desk.labelTertiary }
            }
        }
        VText { anchors.horizontalCenter: parent.horizontalCenter; text: g.label; font.pixelSize: 13 * desk.u; font.weight: Font.DemiBold; color: desk.labelSecondary }
    }

    // Eventi dai feed ICS configurati.
    property var events: []
    property var calendarErrors: []
    property bool calendarsConfigured: false
    property bool calendarsEnabled: false
    P5Support.DataSource {
        id: calReader
        engine: "executable"
        readonly property string path: decodeURIComponent(Qt.resolvedUrl("../code/events.py").toString().replace("file://", ""))
        readonly property string cmd: "python3 '" + path.replace(/'/g, "'\\''") + "' " + desk.calendarDays + " 4 "
            + (Plasmoid.configuration.calendarRevision || 0)
        onCmdChanged: if (desk.showCalendar) connectSource(cmd)
        onNewData: (source, data) => {
            if (source !== cmd) { disconnectSource(source); return; }
            try {
                const result = JSON.parse(data["stdout"]);
                desk.events = result.events;
                desk.calendarErrors = result.errors;
                desk.calendarsConfigured = result.configured;
                desk.calendarsEnabled = result.enabled;
            } catch (e) {
                desk.events = [];
                desk.calendarErrors = ["Calendar helper failed"];
            }
            disconnectSource(source);
        }
        Component.onCompleted: if (desk.showCalendar) connectSource(cmd)
    }
    onShowCalendarChanged: if (showCalendar) calReader.connectSource(calReader.cmd)
    Timer { interval: 300000; repeat: true; running: desk.showCalendar; onTriggered: calReader.connectSource(calReader.cmd) }
    function dayLabel(ms) {
        const d = new Date(ms), t = new Date(clock.date);
        t.setHours(0, 0, 0, 0);
        const days = Math.round((new Date(d.getFullYear(), d.getMonth(), d.getDate()) - t) / 86400000);
        if (days <= 0) return "Today";
        if (days === 1) return "Tomorrow";
        const w = d.toLocaleDateString(desk.systemLocale, "ddd");
        return w.charAt(0).toUpperCase() + w.slice(1) + " " + d.getDate();
    }

    fullRepresentation: Item {
        implicitWidth: stack.width + 2 * desk.pad
        implicitHeight: stack.height + 2 * desk.pad
        Layout.minimumWidth: implicitWidth
        Layout.minimumHeight: implicitHeight
        Layout.preferredWidth: implicitWidth
        Layout.preferredHeight: implicitHeight
        Card {
            id: stack
            x: desk.pad
            y: desk.pad
            width: 640 * desk.u
            height: tiles.implicitHeight

            // ombre morbide sotto ogni piastra
            Repeater {
                model: tiles.tileList
                RectangularShadow {
                    required property var modelData
                    x: modelData.x; y: modelData.y
                    width: modelData.width; height: modelData.height
                    visible: modelData.visible
                    radius: desk.tileRadius
                    blur: 32 * desk.u
                    offset.y: 10 * desk.u
                    color: "#55000000"
                }
            }

            // sfocatura reale dello sfondo, ritagliata sulla forma delle piastre
            // margine extra catturato attorno alle piastre, così la sfocatura non scurisce i bordi
            readonly property real bleed: 48
            property rect wallRect: Qt.rect(0, 0, 1, 1)
            function syncWall() {
                if (!desk.frosted) return;
                const p = tiles.mapToItem(desk.wallpaperItem, 0, 0);
                wallRect = Qt.rect(p.x - bleed, p.y - bleed, tiles.width + 2 * bleed, tiles.height + 2 * bleed);
            }
            Timer { interval: 500; running: desk.frosted; repeat: true; triggeredOnStart: true; onTriggered: stack.syncWall() }
            ShaderEffectSource {
                id: wallSrc
                x: -stack.bleed; y: -stack.bleed
                width: tiles.width + 2 * stack.bleed; height: tiles.height + 2 * stack.bleed
                visible: false
                live: true
                sourceItem: desk.frosted ? desk.wallpaperItem : null
                sourceRect: stack.wallRect
            }
            Item {
                id: tileMask
                x: -stack.bleed; y: -stack.bleed
                width: tiles.width + 2 * stack.bleed; height: tiles.height + 2 * stack.bleed
                visible: false
                layer.enabled: true
                Repeater {
                    model: tiles.tileList
                    Rectangle {
                        required property var modelData
                        x: modelData.x + stack.bleed; y: modelData.y + stack.bleed
                        width: modelData.width; height: modelData.height
                        visible: modelData.visible
                        radius: desk.tileRadius
                    }
                }
            }
            MultiEffect {
                x: -stack.bleed; y: -stack.bleed
                width: tiles.width + 2 * stack.bleed; height: tiles.height + 2 * stack.bleed
                autoPaddingEnabled: false
                visible: desk.frosted
                source: wallSrc
                blurEnabled: true
                blurMax: 64
                blur: 0.85
                saturation: 0.35
                brightness: -0.06
                maskEnabled: true
                maskSource: tileMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }

            Column {
                id: tiles
                width: parent.width
                spacing: 14 * desk.u
                readonly property var tileList: [clockTile, weatherTile, agendaTile, systemTile, mediaTile]

                GlassTile {
                    id: clockTile
                    spacing: 0
                    VText {
                        text: clock.date.toLocaleDateString(desk.systemLocale, Locale.LongFormat)
                        font.pixelSize: 17 * desk.u
                        font.weight: Font.DemiBold
                        color: desk.labelSecondary
                    }
                    Row {
                        x: -3 * desk.u
                        Repeater {
                            model: Qt.formatTime(clock.date, "HH:mm").split("")
                            RollDigit {
                                required property string modelData
                                ch: modelData
                                font.family: Theme.display; font.features: { "tnum": 1 }
                                font.pixelSize: 128 * desk.u
                                font.weight: Font.Light
                                font.letterSpacing: -3 * desk.u
                                color: "#f5ffffff"
                            }
                        }
                    }
                    VisorRail {
                        width: parent.width
                        unit: desk.u
                        clockTime: clock.date
                        motion: !desk.covered
                        beat: desk.beat
                        music: desk.kick
                    }
                }

                GlassTile {
                    id: weatherTile
                    spacing: 14 * desk.u
                    Item {
                        width: parent.width
                        height: weatherHeader.height
                        SectionHeader { id: weatherHeader; label: desk.cityName; icon: "near_me" }
                        VText {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: "H:" + Weather.rounded(Weather.forecastHighs[0]) + "°  L:" + Weather.rounded(Weather.forecastLows[0]) + "°"
                            font.pixelSize: 14 * desk.u
                            font.weight: Font.Medium
                            color: desk.labelSecondary
                        }
                    }
                    Row {
                        spacing: 18 * desk.u
                        VText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Weather.rounded(Weather.temperature) + "°"
                            font.pixelSize: 58 * desk.u
                            font.weight: Font.Light
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 3 * desk.u
                            Row {
                                spacing: 8 * desk.u
                                Sym {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: desk.glyph(desk.code, clock.date.getHours() >= 7 && clock.date.getHours() < 19)
                                    fill: 1
                                    font.pixelSize: 24 * desk.u
                                    color: Theme.text
                                }
                                VText { anchors.verticalCenter: parent.verticalCenter; text: Weather.condition(desk.code); font.pixelSize: 18 * desk.u; font.weight: Font.DemiBold }
                            }
                            VText {
                                text: isNaN(Weather.temperature) ? Weather.updatedAt
                                    : "Feels like " + Weather.rounded(Weather.apparent) + "°  ·  Humidity " + Weather.humidity + "%"
                                font.pixelSize: 13 * desk.u
                                color: desk.labelTertiary
                            }
                        }
                    }
                    Row {
                        id: forecastRow
                        width: parent.width
                        spacing: 10 * desk.u
                        Repeater {
                            model: Math.max(0, Math.min(3, Weather.forecastTimes.length - 1))
                            Rectangle {
                                id: forecast
                                required property int index
                                readonly property int day: index + 1
                                width: (forecastRow.width - 2 * forecastRow.spacing) / 3
                                height: 78 * desk.u
                                radius: 18 * desk.u
                                color: "#14ffffff"
                                border.width: 1
                                border.color: "#14ffffff"
                                Column {
                                    anchors.centerIn: parent
                                    spacing: 4 * desk.u
                                    VText {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: Weather.dayLabel(forecast.day).slice(0, 3)
                                        font.pixelSize: 13 * desk.u
                                        font.weight: Font.DemiBold
                                        color: desk.labelSecondary
                                    }
                                    Sym { anchors.horizontalCenter: parent.horizontalCenter; text: desk.glyph(Weather.forecastCodes[forecast.day], true); fill: 1; font.pixelSize: 22 * desk.u; color: Theme.text }
                                    VText {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: Weather.rounded(Weather.forecastHighs[forecast.day]) + "°  " + Weather.rounded(Weather.forecastLows[forecast.day]) + "°"
                                        font.pixelSize: 14 * desk.u
                                    }
                                }
                            }
                        }
                    }
                }

                GlassTile {
                    id: agendaTile
                    visible: desk.showCalendar
                    spacing: 10 * desk.u
                    SectionHeader { label: "Calendar"; icon: "calendar_today" }
                    VText {
                        visible: desk.events.length === 0 && desk.calendarErrors.length === 0
                        text: !desk.calendarsConfigured ? "Add a calendar feed in widget settings"
                            : !desk.calendarsEnabled ? "No calendars enabled"
                            : desk.calendarDays === 1 ? "No events today" : "No events in the next " + desk.calendarDays + " days"
                        font.pixelSize: 14 * desk.u
                        color: desk.labelTertiary
                    }
                    VText {
                        visible: desk.calendarErrors.length > 0
                        width: parent.width
                        text: "Calendar error: " + desk.calendarErrors.join("; ")
                        wrapMode: Text.Wrap
                        font.pixelSize: 13 * desk.u
                        color: desk.appleRed
                    }
                    Repeater {
                        model: desk.events
                        Item {
                            id: ev
                            required property var modelData
                            readonly property bool now: !modelData.allDay && modelData.start <= clock.date.getTime() && clock.date.getTime() < modelData.end
                            width: parent.width
                            height: 44 * desk.u
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 4 * desk.u
                                height: parent.height - 6 * desk.u
                                radius: width / 2
                                color: ev.modelData.color || desk.appleBlue
                            }
                            Column {
                                x: 14 * desk.u
                                width: parent.width - x
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2 * desk.u
                                VText { width: parent.width; elide: Text.ElideRight; text: ev.modelData.title; font.pixelSize: 16 * desk.u; font.weight: Font.DemiBold }
                                VText {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: desk.dayLabel(ev.modelData.start) + "  ·  "
                                        + (ev.modelData.allDay ? "All day" : ev.now ? "In progress" : Qt.formatTime(new Date(ev.modelData.start), "HH:mm"))
                                        + (ev.modelData.calendar ? "  ·  " + ev.modelData.calendar : "")
                                    font.pixelSize: 13 * desk.u
                                    color: ev.now ? desk.appleBlue : desk.labelTertiary
                                }
                            }
                        }
                    }
                }

                GlassTile {
                    id: systemTile
                    spacing: 16 * desk.u
                    SectionHeader { label: "System"; icon: "memory" }
                    Row {
                        width: parent.width
                        spacing: (width - 4 * 92 * desk.u) / 3
                        Ring { label: "CPU"; tint: desk.appleBlue; value: SysStats.rounded(SysStats.cpu * 100) + "%"; sub: SysStats.rounded(SysStats.cpuTemp) + "°"; level: SysStats.cpu }
                        Ring { label: "GPU"; tint: desk.applePurple; value: SysStats.rounded(SysStats.gpu * 100) + "%"; sub: SysStats.rounded(SysStats.gpuTemp) + "°"; level: SysStats.gpu }
                        Ring { label: "RAM"; tint: desk.appleGreen; value: SysStats.formatGiB(SysStats.memoryUsedGiB); sub: "GB"; level: SysStats.memoryUsedGiB / Math.max(1, SysStats.memoryTotalGiB) }
                        Ring { label: "VRAM"; tint: desk.appleOrange; value: SysStats.formatGiB(SysStats.vramUsedGiB); sub: "GB"; level: SysStats.vramUsedGiB / Math.max(1, SysStats.vramTotalGiB) }
                    }
                    Item {
                        width: parent.width
                        height: 30 * desk.u
                        Row {
                            spacing: 8 * desk.u
                            Chip {
                                Sym { anchors.verticalCenter: parent.verticalCenter; text: "hard_drive"; fill: 1; font.pixelSize: 15 * desk.u; color: desk.labelSecondary }
                                VText { anchors.verticalCenter: parent.verticalCenter; text: "Disk " + SysStats.rounded(SysStats.disk * 100) + "%"; font.pixelSize: 13 * desk.u; color: desk.labelSecondary }
                            }
                            Chip {
                                Sym { anchors.verticalCenter: parent.verticalCenter; text: "swap_vert"; font.pixelSize: 15 * desk.u; color: desk.labelSecondary }
                                VText { anchors.verticalCenter: parent.verticalCenter; text: "↓ " + SysStats.formatRate(SysStats.netDownKib) + "   ↑ " + SysStats.formatRate(SysStats.netUpKib); font.pixelSize: 13 * desk.u; color: desk.labelSecondary }
                            }
                        }
                        Chip {
                            anchors.right: parent.right
                            clickable: true
                            Accessible.role: Accessible.Button
                            Accessible.name: "Open System Monitor"
                            Accessible.onPressAction: sysmon.connectSource("plasma-systemmonitor")
                            onClicked: sysmon.connectSource("plasma-systemmonitor")
                            VText { anchors.verticalCenter: parent.verticalCenter; text: "System Monitor"; font.pixelSize: 13 * desk.u; font.weight: Font.Medium }
                            Sym { anchors.verticalCenter: parent.verticalCenter; text: "arrow_outward"; font.pixelSize: 14 * desk.u; color: Theme.text }
                        }
                    }
                }

                GlassTile {
                    id: mediaTile
                    visible: Media.hasPlayer
                    Item {
                        width: parent.width
                        height: 72 * desk.u
                        // cambio brano: esce tutto insieme, poi rientra con copertina e testi già pronti
                        Connections { target: desk; function onTrackReady() { trackSwap.restart(); } }
                        SequentialAnimation {
                            id: trackSwap
                            ParallelAnimation {
                                NumberAnimation { targets: [cover, nowText]; property: "opacity"; to: 0; duration: 170; easing.type: Easing.InCubic }
                                NumberAnimation { target: cover; property: "scale"; to: 0.94; duration: 170; easing.type: Easing.InCubic }
                                NumberAnimation { target: nowShift; property: "y"; to: -4 * desk.u; duration: 170; easing.type: Easing.InCubic }
                            }
                            ScriptAction { script: { desk.applyTrack(); nowShift.y = 6 * desk.u; } }
                            ParallelAnimation {
                                NumberAnimation { target: cover; property: "opacity"; to: 1; duration: 320; easing.type: Easing.OutCubic }
                                NumberAnimation { target: cover; property: "scale"; to: 1; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                                SequentialAnimation {
                                    PauseAnimation { duration: 60 }
                                    ParallelAnimation {
                                        NumberAnimation { target: nowText; property: "opacity"; to: 1; duration: 320; easing.type: Easing.OutCubic }
                                        NumberAnimation { target: nowShift; property: "y"; to: 0; duration: 420; easing.type: Easing.OutCubic }
                                    }
                                }
                            }
                        }
                        Rectangle {
                            id: cover
                            anchors.verticalCenter: parent.verticalCenter
                            width: 64 * desk.u; height: width
                            radius: 14 * desk.u
                            color: "#1fffffff"
                            Rectangle { id: coverMask; anchors.fill: parent; radius: parent.radius; visible: false; layer.enabled: true }
                            Image {
                                anchors.fill: parent
                                layer.enabled: true
                                layer.effect: MultiEffect { maskEnabled: true; maskSource: coverMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
                                source: desk.shownArt
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                sourceSize: Qt.size(256, 256)
                            }
                            Sym { anchors.centerIn: parent; visible: !desk.shownArt; text: "music_note"; fill: 1; font.pixelSize: 32 * desk.u; color: desk.labelSecondary }
                        }
                        Column {
                            id: nowText
                            anchors.left: cover.right
                            anchors.leftMargin: 16 * desk.u
                            anchors.right: controls.left
                            anchors.rightMargin: 16 * desk.u
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2 * desk.u
                            transform: Translate { id: nowShift }
                            VText { width: parent.width; elide: Text.ElideRight; text: desk.shownTitle || "Not Playing"; font.pixelSize: 16 * desk.u; font.weight: Font.DemiBold; color: Theme.text }
                            VText { width: parent.width; elide: Text.ElideRight; visible: text !== ""; text: desk.shownArtist; font.pixelSize: 14 * desk.u; color: desk.labelTertiary }
                        }
                        Row {
                            id: controls
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 10 * desk.u
                            RoundIconButton { anchors.verticalCenter: parent.verticalCenter; size: 42 * desk.u; glyph: "skip_previous"; onClicked: if (Media.player) Media.player.previous() }
                            RoundIconButton { anchors.verticalCenter: parent.verticalCenter; size: 50 * desk.u; primary: true; glyph: Media.playing ? "pause" : "play_arrow"; onClicked: if (Media.player) Media.player.togglePlaying() }
                            RoundIconButton { anchors.verticalCenter: parent.verticalCenter; size: 42 * desk.u; glyph: "skip_next"; onClicked: if (Media.player) Media.player.next() }
                        }
                    }
                    Column {
                        width: parent.width
                        spacing: 2 * desk.u
                        Slider {
                            width: parent.width
                            height: 18 * desk.u
                            enabled: desk.canSeek
                            value: desk.playProg
                            animate: false
                            // trascinando, il punto segue il dito; al rilascio l'orologio riparte da lì
                            onPressedChanged: desk.scrubbing = pressed
                            onMoved: value => {
                                if (!desk.canSeek) return;
                                const target = value * Media.player.length;
                                if (pressed) {
                                    playGlide.stop();
                                    desk.playErr = 0;
                                    desk.playPos = target;
                                } else {
                                    desk.glideTo(target);
                                }
                                Media.player.position = target;
                            }
                        }
                        Item {
                            width: parent.width
                            height: 16 * desk.u
                            VText { text: Media.fmt(desk.playPos); font.pixelSize: 12 * desk.u; color: desk.labelTertiary }
                            VText { anchors.right: parent.right; text: Media.fmt(Media.hasPlayer ? Media.player.length : 0); font.pixelSize: 12 * desk.u; color: desk.labelTertiary }
                        }
                    }
                    // la posizione non arriva da MPRIS: viene interrogata mentre la piastra è visibile
                    Timer { running: Media.hasPlayer && Media.playing && !desk.covered; interval: 1000; repeat: true; triggeredOnStart: true; onTriggered: if (Media.player) Media.player.pollPosition() }
                }
            }
        }
    }
}
