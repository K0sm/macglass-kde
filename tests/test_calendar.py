import importlib.util
import json
import os
from pathlib import Path
import stat
import subprocess
import tempfile
import time
import unittest
from datetime import datetime, timezone
from unittest.mock import patch
from urllib.error import URLError
from urllib.request import Request


ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location(
    "alley_events", ROOT / "plasmoids/org.macglass.alleydesk/contents/code/events.py")
events = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(events)

ICAL = b"""BEGIN:VCALENDAR
VERSION:2.0
PRODID:-//MacGlass tests//EN
BEGIN:VEVENT
UID:series
DTSTART:20300101T100000Z
DTEND:20300101T110000Z
RRULE:FREQ=DAILY;COUNT=4
EXDATE:20300102T100000Z
SUMMARY:Daily
END:VEVENT
BEGIN:VEVENT
UID:series
RECURRENCE-ID:20300103T100000Z
DTSTART:20300103T120000Z
DTEND:20300103T130000Z
SUMMARY:Moved
END:VEVENT
BEGIN:VEVENT
UID:holiday
DTSTART;VALUE=DATE:20300102
DTEND;VALUE=DATE:20300103
SUMMARY:Holiday
END:VEVENT
END:VCALENDAR
"""


class CalendarTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        env = patch.dict(os.environ, {"XDG_CONFIG_HOME": self.tmp.name, "TZ": "UTC"})
        env.start()
        time.tzset()
        self.addCleanup(time.tzset)
        self.addCleanup(env.stop)

    def test_feed_storage_permissions_and_backup(self):
        feeds = [{"name": "Personal", "url": "webcal://example.test/secret"}]
        events.save_feeds(feeds)
        path = events.config_path()
        self.assertEqual(events.load_feeds(), feeds)
        self.assertEqual(stat.S_IMODE(path.stat().st_mode), 0o600)
        events.save_feeds([])
        backup = path.with_suffix(".json.bak")
        self.assertEqual(json.loads(backup.read_text()), feeds)
        self.assertEqual(stat.S_IMODE(backup.stat().st_mode), 0o600)

    def test_invalid_urls_and_insecure_redirect(self):
        for url in ("http://example.test/calendar", "https://user:pass@example.test/", "file:///etc/passwd"):
            with self.subTest(url=url), self.assertRaises(ValueError):
                events.feed_url(url)
        self.assertEqual(events.feed_url("webcal://example.test/feed"), "https://example.test/feed")
        with self.assertRaises(ValueError):
            events.SecureRedirect().redirect_request(Request("https://example.test"), None, 302, "", {}, "http://example.test")

    def test_recurring_exceptions_and_all_day_events(self):
        with patch.object(events, "fetch", return_value=ICAL):
            result = events.read_events([{"name": "Work", "url": "https://example.test/feed"}],
                                        7, 10, datetime(2030, 1, 1, 9, tzinfo=timezone.utc))
        self.assertEqual(result["errors"], [])
        self.assertEqual([e["title"] for e in result["events"]], ["Daily", "Holiday", "Moved", "Daily"])
        self.assertTrue(result["events"][1]["allDay"])
        self.assertEqual(datetime.fromtimestamp(result["events"][2]["start"] / 1000, timezone.utc).hour, 12)

    def test_failed_feed_does_not_hide_other_events_or_expose_url(self):
        feeds = [{"name": "Broken", "url": "https://example.test/private-token"},
                 {"name": "Working", "url": "https://example.test/other"}]
        with patch.object(events, "fetch", side_effect=[URLError("private-token"), ICAL]):
            result = events.read_events(feeds, 7, 2, datetime(2030, 1, 1, 9, tzinfo=timezone.utc))
        self.assertEqual(len(result["events"]), 2)
        self.assertEqual(result["errors"], ["Broken: URLError"])
        self.assertNotIn("private-token", json.dumps(result))

    def test_invalid_config_fails_instead_of_overwriting(self):
        path = events.config_path()
        path.parent.mkdir()
        path.write_text("invalid json")
        with self.assertRaises(json.JSONDecodeError):
            events.load_feeds()
        self.assertEqual(path.read_text(), "invalid json")

    def test_calendar_dialog_adds_feed_without_url_in_arguments(self):
        responses = [
            subprocess.CompletedProcess([], 0, "add\n"),
            subprocess.CompletedProcess([], 0, "Personal\n"),
            subprocess.CompletedProcess([], 0, "webcal://example.test/secret\n"),
            subprocess.CompletedProcess([], 1, ""),
        ]
        with patch.object(events, "dialog", side_effect=responses) as dialog, \
             patch.object(events, "refresh_widgets") as refresh:
            events.configure()
        refresh.assert_called_once()
        self.assertEqual(events.load_feeds(), [{"name": "Personal", "url": "webcal://example.test/secret"}])
        self.assertNotIn("webcal://example.test/secret", str(dialog.call_args_list))

    def test_manage_existing_calendar_and_refresh(self):
        events.save_feeds([{"name": "Old", "url": "webcal://example.test/old-secret"}])
        responses = [
            subprocess.CompletedProcess([], 0, "edit-0\n"),
            subprocess.CompletedProcess([], 0, "rename\n"),
            subprocess.CompletedProcess([], 0, "New\n"),
            subprocess.CompletedProcess([], 0, "url\n"),
            subprocess.CompletedProcess([], 0, "webcal://example.test/new-secret\n"),
            subprocess.CompletedProcess([], 0, "color\n"),
            subprocess.CompletedProcess([], 0, "#12ab34\n"),
            subprocess.CompletedProcess([], 0, "toggle\n"),
            subprocess.CompletedProcess([], 1, ""),
            subprocess.CompletedProcess([], 0, "refresh\n"),
            subprocess.CompletedProcess([], 1, ""),
        ]
        with patch.object(events, "dialog", side_effect=responses) as dialog, \
             patch.object(events, "refresh_widgets") as refresh:
            events.configure()
        self.assertEqual(events.load_feeds(), [{"name": "New", "url": "webcal://example.test/new-secret",
                                                 "color": "#12ab34", "enabled": False}])
        self.assertEqual(refresh.call_count, 5)
        self.assertNotIn("new-secret", str(dialog.call_args_list))

    def test_disabled_calendars_are_not_fetched_and_colors_are_preserved(self):
        feeds = [{"name": "Disabled", "url": "https://example.test/a", "enabled": False},
                 {"name": "Enabled", "url": "https://example.test/b", "color": "#12ab34"}]
        with patch.object(events, "fetch", return_value=ICAL) as fetch:
            result = events.read_events(feeds, 7, 4, datetime(2030, 1, 1, 9, tzinfo=timezone.utc))
        fetch.assert_called_once_with("https://example.test/b")
        self.assertEqual({event["color"] for event in result["events"]}, {"#12ab34"})
        with patch.object(events, "fetch") as fetch:
            disabled = events.read_events(feeds[:1], 7, 4, datetime(2030, 1, 1, 9, tzinfo=timezone.utc))
        fetch.assert_not_called()
        self.assertFalse(disabled["enabled"])

    def test_remove_calendar_requires_confirmation(self):
        feeds = [{"name": "One", "url": "https://example.test/secret"}]
        events.save_feeds(feeds)
        responses = [subprocess.CompletedProcess([], 0, "remove\n"),
                     subprocess.CompletedProcess([], 1, ""),
                     subprocess.CompletedProcess([], 0, "remove\n"),
                     subprocess.CompletedProcess([], 0, "")]
        with patch.object(events, "dialog", side_effect=responses), \
             patch.object(events, "refresh_widgets") as refresh:
            events.edit_calendar(feeds, 0)
        self.assertEqual(events.load_feeds(), [])
        refresh.assert_called_once()

    def test_refresh_failure_is_reported(self):
        with patch.object(events.subprocess, "run",
                          return_value=subprocess.CompletedProcess([], 1, "", "error")):
            with self.assertRaises(RuntimeError):
                events.refresh_widgets()

    def test_bad_recurrence_reports_error_without_exposing_feed(self):
        invalid = ICAL.replace(b"FREQ=DAILY;COUNT=4", b"FREQ=BOGUS")
        with patch.object(events, "fetch", return_value=invalid):
            result = events.read_events([{"name": "Work", "url": "https://example.test/secret"}],
                                        7, 10, datetime(2030, 1, 1, 9, tzinfo=timezone.utc))
        self.assertEqual(result["events"], [])
        self.assertEqual(len(result["errors"]), 1)
        self.assertNotIn("secret", json.dumps(result))

    def test_floating_and_ongoing_events(self):
        data = b"""BEGIN:VCALENDAR
VERSION:2.0
BEGIN:VEVENT
UID:floating
DTSTART:20300101T083000
DTEND:20300101T093000
SUMMARY:Ongoing
END:VEVENT
END:VCALENDAR
"""
        with patch.object(events, "fetch", return_value=data):
            result = events.read_events([{"name": "Local", "url": "https://example.test/feed"}],
                                        1, 4, datetime(2030, 1, 1, 9, tzinfo=timezone.utc))
        self.assertEqual([event["title"] for event in result["events"]], ["Ongoing"])


if __name__ == "__main__":
    unittest.main()
