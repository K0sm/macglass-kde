pragma Singleton
import QtQuick


// Open-Meteo per la città scelta nelle impostazioni del widget (coordinate impostate da main.qml).
Item {
    id: root

    property real latitude: NaN
    property real longitude: NaN
    readonly property bool located: !isNaN(latitude) && !isNaN(longitude)

    property real temperature: NaN
    property real apparent: NaN
    property int humidity: 0
    property real wind: 0
    property int cloudCover: 0
    property int weatherCode: -1
    property var forecastTimes: []
    property var forecastCodes: []
    property var forecastHighs: []
    property var forecastLows: []
    property var forecastRain: []
    property string updatedAt: "Waiting for data"
    property bool requestFailed: false
    property int requestGeneration: 0

    readonly property string url: "https://api.open-meteo.com/v1/forecast?latitude=" + latitude + "&longitude=" + longitude
        + "&current=temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,wind_speed_10m,cloud_cover"
        + "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max"
        + "&timezone=auto&forecast_days=4"
    onUrlChanged: refresh()

    function condition(code) {
        if (code === 0) return "Clear";
        if (code === 1) return "Mostly clear";
        if (code === 2) return "Partly cloudy";
        if (code === 3) return "Overcast";
        if (code === 45 || code === 48) return "Fog";
        if (code >= 51 && code <= 57) return "Drizzle";
        if (code >= 61 && code <= 67) return "Rain";
        if (code >= 71 && code <= 77) return "Snow";
        if (code >= 80 && code <= 82) return "Rain showers";
        if (code >= 85 && code <= 86) return "Snow showers";
        if (code >= 95) return "Thunderstorm";
        return "Weather data";
    }

    function iconFor(code) {
        if (code === 0) return "weather-clear";
        if (code === 1) return "weather-few-clouds";
        if (code === 2) return "weather-clouds";
        if (code === 3) return "weather-overcast";
        if (code === 45 || code === 48) return "weather-fog";
        if (code >= 51 && code <= 57) return "weather-showers-scattered";
        if (code >= 61 && code <= 67) return "weather-showers";
        if (code >= 71 && code <= 77) return "weather-snow";
        if (code >= 80 && code <= 82) return "weather-showers";
        if (code >= 85 && code <= 86) return "weather-snow";
        if (code >= 95) return "weather-storm";
        return "weather-none-available";
    }

    function dayLabel(index) {
        if (index === 0) return "Today";
        const dateText = forecastTimes[index];
        if (!dateText) return "—";
        const date = new Date(dateText + "T12:00:00");
        return date.toLocaleDateString(Qt.locale(), "dddd");
    }

    function rounded(value) { return isNaN(value) ? "—" : Math.round(value); }

    function loadWeather(raw) {
        try {
            const data = JSON.parse(raw);
            temperature = Number(data.current.temperature_2m);
            apparent = Number(data.current.apparent_temperature);
            humidity = Number(data.current.relative_humidity_2m);
            wind = Number(data.current.wind_speed_10m);
            cloudCover = Number(data.current.cloud_cover);
            weatherCode = Number(data.current.weather_code);
            forecastTimes = data.daily.time || [];
            forecastCodes = data.daily.weather_code || [];
            forecastHighs = data.daily.temperature_2m_max || [];
            forecastLows = data.daily.temperature_2m_min || [];
            forecastRain = data.daily.precipitation_probability_max || [];
            updatedAt = "Updated " + Qt.formatTime(new Date(), "hh:mm");
            requestFailed = false;
        } catch (error) {
            updatedAt = "Data unavailable";
            requestFailed = true;
            console.warn("Weather response could not be parsed");
        }
    }

    function refresh() {
        if (!located) return;
        const generation = ++requestGeneration;
        const xhr = new XMLHttpRequest();
        xhr.timeout = 8000;
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE) return;
            if (generation !== requestGeneration) return;
            if (xhr.status === 200) loadWeather(xhr.responseText);
            else {
                updatedAt = xhr.status ? "Weather HTTP " + xhr.status : "Weather connection failed";
                requestFailed = true;
                console.warn("Weather request failed (HTTP status " + xhr.status + ")");
            }
        };
        xhr.open("GET", url);
        xhr.send();
    }

    Timer {
        interval: root.requestFailed ? 60 * 1000 : 15 * 60 * 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
