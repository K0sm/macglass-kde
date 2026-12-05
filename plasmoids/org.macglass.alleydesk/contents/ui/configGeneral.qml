import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.plasma.plasma5support as P5Support

// Impostazioni: città del meteo e calendari ICS.
KCM.SimpleKCM {
    id: page

    property alias cfg_cityName: cityField.text
    property real cfg_latitude
    property real cfg_longitude
    property alias cfg_showCalendar: showCal.checked
    property alias cfg_calendarDays: days.value
    property var results: []
    property string searchState: ""

    function search() {
        const q = searchField.text.trim();
        if (!q) return;
        searchState = "Searching…";
        const xhr = new XMLHttpRequest();
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE) return;
            try {
                page.results = xhr.status === 200 ? (JSON.parse(xhr.responseText).results || []) : [];
                page.searchState = page.results.length ? "" : (xhr.status === 200 ? "No city found" : "No connection");
            } catch (e) {
                page.results = [];
                page.searchState = "No connection";
            }
        };
        xhr.open("GET", "https://geocoding-api.open-meteo.com/v1/search?count=6&format=json&language="
            + Qt.locale().name.split("_")[0] + "&name=" + encodeURIComponent(q));
        xhr.send();
    }

    P5Support.DataSource {
        id: calendarSetup
        engine: "executable"
        onNewData: source => disconnectSource(source)
    }

    Kirigami.FormLayout {
        QQC2.TextField {
            id: cityField
            Kirigami.FormData.label: "City name:"
        }
        QQC2.Label {
            text: "%1, %2".arg(page.cfg_latitude.toFixed(4)).arg(page.cfg_longitude.toFixed(4))
            opacity: 0.7
        }
        RowLayout {
            Kirigami.FormData.label: "Find a city:"
            QQC2.TextField {
                id: searchField
                placeholderText: "e.g. Taranto"
                onAccepted: page.search()
            }
            QQC2.Button {
                icon.name: "search"
                text: "Search"
                onClicked: page.search()
            }
        }
        QQC2.Label {
            visible: page.searchState !== ""
            text: page.searchState
            opacity: 0.7
        }
        Repeater {
            model: page.results
            QQC2.Button {
                required property var modelData
                flat: true
                text: [modelData.name, modelData.admin1, modelData.country].filter(x => x).join(", ")
                onClicked: {
                    cityField.text = modelData.name;
                    page.cfg_latitude = modelData.latitude;
                    page.cfg_longitude = modelData.longitude;
                    page.results = [];
                }
            }
        }

        Item { Kirigami.FormData.isSection: true }

        QQC2.CheckBox {
            id: showCal
            Kirigami.FormData.label: "Calendar:"
            text: "Show events from calendar feeds"
        }
        QQC2.SpinBox {
            id: days
            Kirigami.FormData.label: "Days ahead:"
            enabled: showCal.checked
            from: 1
            to: 31
        }
        QQC2.Button {
            Kirigami.FormData.label: "Calendar feeds:"
            enabled: showCal.checked
            text: "Manage calendar feeds…"
            onClicked: {
                const path = decodeURIComponent(Qt.resolvedUrl("../code/events.py").toString().replace("file://", ""));
                calendarSetup.connectSource("python3 '" + path.replace(/'/g, "'\\''") + "' --configure");
            }
        }
        QQC2.Label {
            visible: showCal.checked
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.WordWrap
            text: "Add and manage calendars, colours and feed links here. Keep private links secret."
            opacity: 0.7
        }
    }
}
