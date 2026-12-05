import importlib.util
import os
from pathlib import Path
import subprocess
import sys
import unittest


ROOT = Path(__file__).resolve().parents[1]


@unittest.skipUnless(importlib.util.find_spec("PyQt6"), "PyQt6 is needed to exercise the QML component")
class WeatherTests(unittest.TestCase):
    def test_bad_response_is_reported_and_valid_response_recovers(self):
        directory = (ROOT / "plasmoids/org.macglass.alleydesk/contents/ui").as_uri()
        script = """
import sys
from PyQt6.QtCore import QUrl
from PyQt6.QtGui import QGuiApplication
from PyQt6.QtQml import QQmlComponent, QQmlEngine
app = QGuiApplication([])
engine = QQmlEngine()
component = QQmlComponent(engine)
component.setData(sys.argv[1].encode(), QUrl())
obj = component.create()
if obj is None:
    raise RuntimeError([error.toString() for error in component.errors()])
assert obj.property("failed")
assert obj.property("recovered")
"""
        qml = f"""
import QtQuick
import "{directory}" as Desk
QtObject {{
    property bool failed: false
    property bool recovered: false
    Component.onCompleted: {{
        Desk.Weather.loadWeather("invalid")
        failed = Desk.Weather.requestFailed && Desk.Weather.updatedAt === "Data unavailable"
        Desk.Weather.loadWeather(JSON.stringify({{
            current: {{ temperature_2m: 12, apparent_temperature: 11,
                relative_humidity_2m: 50, wind_speed_10m: 3, cloud_cover: 0, weather_code: 0 }},
            daily: {{ time: ["2030-01-01"], weather_code: [0], temperature_2m_max: [14],
                temperature_2m_min: [8], precipitation_probability_max: [0] }}
        }}))
        recovered = !Desk.Weather.requestFailed && Desk.Weather.temperature === 12
            && Desk.Weather.forecastTimes.length === 1
    }}
}}
"""
        result = subprocess.run([sys.executable, "-c", script, qml], capture_output=True, text=True,
                                env={**os.environ, "QT_QPA_PLATFORM": "offscreen"}, timeout=20)
        self.assertEqual(result.returncode, 0, result.stderr)


if __name__ == "__main__":
    unittest.main()
