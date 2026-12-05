#!/usr/bin/env python3
"""Calendari ICS diretti per la colonna Alley."""
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
from datetime import date, datetime, time, timedelta
from urllib.error import HTTPError, URLError
from urllib.parse import urlsplit, urlunsplit
from urllib.request import HTTPRedirectHandler, Request, build_opener

MAX_BYTES = 5 * 1024 * 1024
COLOR = "#9a9cff"


def config_path():
    return Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config") / "macglass" / "calendar-feeds.json"


def feed_url(url):
    parts = urlsplit(url.strip())
    if parts.scheme.lower() not in ("https", "webcal") or not parts.hostname or parts.username or parts.password:
        raise ValueError("Use an HTTPS or webcal URL without embedded credentials.")
    return urlunsplit(("https", parts.netloc, parts.path, parts.query, ""))


def load_feeds():
    path = config_path()
    if not path.exists():
        return []
    with path.open(encoding="utf-8") as file:
        feeds = json.load(file)
    if not isinstance(feeds, list):
        raise ValueError("Calendar configuration must be a list.")
    for feed in feeds:
        if not isinstance(feed, dict) or not isinstance(feed.get("name"), str) or not isinstance(feed.get("url"), str):
            raise ValueError("Invalid calendar configuration.")
        color = feed.get("color", COLOR)
        if not isinstance(feed.get("enabled", True), bool) or not isinstance(color, str) or not re.fullmatch(r"#[0-9a-fA-F]{6}", color):
            raise ValueError("Invalid calendar settings.")
        feed_url(feed["url"])
    return feeds


def save_feeds(feeds):
    path = config_path()
    path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    fd, tmp = tempfile.mkstemp(prefix=".calendar-feeds-", dir=path.parent)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as file:
            json.dump(feeds, file, ensure_ascii=False, indent=2)
            file.write("\n")
        if path.exists():
            backup = path.with_suffix(".json.bak")
            fd_backup = os.open(backup, os.O_WRONLY | os.O_CREAT | os.O_TRUNC | os.O_NOFOLLOW, 0o600)
            with os.fdopen(fd_backup, "w", encoding="utf-8") as file:
                os.fchmod(file.fileno(), 0o600)
                file.write(path.read_text(encoding="utf-8"))
        os.replace(tmp, path)
    finally:
        if os.path.exists(tmp):
            os.unlink(tmp)


def dialog(*args):
    return subprocess.run(["kdialog", *args], text=True, capture_output=True, check=False)


def refresh_widgets():
    script = """desktops().forEach(function(d) {
    d.widgets("org.macglass.alleydesk").forEach(function(w) {
        w.currentConfigGroup = ["General"];
        w.writeConfig("calendarRevision", Number(w.readConfig("calendarRevision") || 0) + 1);
        w.reloadConfig();
    });
});"""
    result = subprocess.run(
        ["qdbus6", "org.kde.plasmashell", "/PlasmaShell", "org.kde.PlasmaShell.evaluateScript", script],
        capture_output=True, text=True, check=False)
    if result.returncode:
        raise RuntimeError("Could not request an immediate calendar refresh.")


def prompt_text(title, message):
    result = dialog("--title", title, "--inputbox", message)
    return result.stdout.strip() if result.returncode == 0 else None


def edit_calendar(feeds, index):
    feed = feeds[index]
    while True:
        enabled = feed.get("enabled", True)
        result = dialog("--title", feed["name"], "--menu", "Choose an action:",
                        "rename", "Rename calendar",
                        "url", "Replace feed URL",
                        "color", f"Choose colour ({feed.get('color', COLOR)})",
                        "toggle", "Disable calendar" if enabled else "Enable calendar",
                        "remove", "Remove calendar")
        if result.returncode:
            return
        action = result.stdout.strip()
        if action == "rename":
            name = prompt_text("Calendar name", "New name for this calendar:")
            if name is None:
                continue
            if not name:
                dialog("--error", "The calendar name cannot be empty.")
                continue
            feed["name"] = name
        elif action == "url":
            url = prompt_text("Calendar feed", "New private HTTPS or webcal ICS feed URL:")
            if url is None:
                continue
            try:
                feed_url(url)
            except ValueError as exc:
                dialog("--error", str(exc))
                continue
            feed["url"] = url
        elif action == "color":
            choice = dialog("--title", "Calendar colour", "--default", feed.get("color", COLOR), "--getcolor")
            if choice.returncode:
                continue
            color = choice.stdout.strip()
            if not re.fullmatch(r"#[0-9a-fA-F]{6}", color):
                dialog("--error", "Invalid calendar colour.")
                continue
            feed["color"] = color
        elif action == "toggle":
            feed["enabled"] = not enabled
        elif action == "remove":
            if dialog("--yesno", f"Remove {feed['name']}?").returncode:
                continue
            feeds.pop(index)
        else:
            raise ValueError("Invalid calendar selection.")
        save_feeds(feeds)
        refresh_widgets()
        if action == "remove":
            return


def configure():
    try:
        feeds = load_feeds()
        while True:
            choices = ["add", "Add a calendar", "refresh", "Refresh calendars now"]
            for index, feed in enumerate(feeds):
                status = "On" if feed.get("enabled", True) else "Off"
                choices.extend([f"edit-{index}", f"{feed['name']} ({status}, {feed.get('color', COLOR)})"])
            result = dialog("--title", "Alley calendars", "--menu",
                            "Private feed URLs grant access to your calendar. Keep them secret.",
                            *choices)
            if result.returncode:
                return
            action = result.stdout.strip()
            if action == "add":
                name = prompt_text("Calendar name", "Name for this calendar:")
                if name is None:
                    continue
                if not name:
                    dialog("--error", "The calendar name cannot be empty.")
                    continue
                url = prompt_text("Calendar feed", "Private HTTPS or webcal ICS feed URL:")
                if url is None:
                    continue
                try:
                    feed_url(url)
                except ValueError as exc:
                    dialog("--error", str(exc))
                    continue
                feeds.append({"name": name, "url": url})
                save_feeds(feeds)
                refresh_widgets()
            elif action == "refresh":
                refresh_widgets()
            elif action.startswith("edit-"):
                index = int(action.removeprefix("edit-"))
                if not 0 <= index < len(feeds):
                    raise ValueError("Invalid calendar selection.")
                edit_calendar(feeds, index)
            else:
                raise ValueError("Invalid calendar selection.")
    except (OSError, ValueError, RuntimeError) as exc:
        dialog("--error", f"Could not configure or refresh calendars: {type(exc).__name__}. "
               "Saved changes remain; automatic refresh retries in five minutes.")
        raise


class SecureRedirect(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        if urlsplit(newurl).scheme.lower() != "https":
            raise ValueError("Calendar redirects must use HTTPS.")
        return super().redirect_request(req, fp, code, msg, headers, newurl)


def fetch(url):
    request = Request(feed_url(url), headers={"User-Agent": "MacGlass-Calendar/1.0"})
    with build_opener(SecureRedirect()).open(request, timeout=15) as response:
        data = response.read(MAX_BYTES + 1)
    if len(data) > MAX_BYTES:
        raise ValueError("Calendar feed is too large.")
    return data


def local_datetime(value, tz):
    if isinstance(value, datetime):
        return value.replace(tzinfo=tz) if value.tzinfo is None else value.astimezone(tz)
    if isinstance(value, date):
        return datetime.combine(value, time.min, tz)
    raise ValueError("Invalid event date.")


def read_events(feeds, days, limit, now=None):
    from dateutil.tz import tzlocal
    from icalendar import Calendar
    import recurring_ical_events

    tz = tzlocal()
    now = (now or datetime.now(tz)).astimezone(tz)
    start = now.replace(hour=0, minute=0, second=0, microsecond=0)
    end = start + timedelta(days=days)
    events, errors = [], []
    for feed in feeds:
        if not feed.get("enabled", True):
            continue
        try:
            calendar = Calendar.from_ical(fetch(feed["url"]))
            if calendar.name != "VCALENDAR":
                raise ValueError("Not a calendar.")
            for event in recurring_ical_events.of(calendar).between(start, end):
                if str(event.get("STATUS", "")).upper() == "CANCELLED":
                    continue
                raw_start = event.decoded("DTSTART")
                all_day = isinstance(raw_start, date) and not isinstance(raw_start, datetime)
                event_start = local_datetime(raw_start, tz)
                raw_end = event.decoded("DTEND") if event.get("DTEND") else None
                event_end = local_datetime(raw_end, tz) if raw_end else event_start + (
                    event.decoded("DURATION") if event.get("DURATION") else timedelta(days=1) if all_day else timedelta())
                if (event_end <= (start if all_day else now) and event_start < now) or event_start >= end:
                    continue
                events.append({"title": str(event.get("SUMMARY") or "(untitled)"),
                               "start": int(event_start.timestamp() * 1000),
                               "end": int(event_end.timestamp() * 1000), "allDay": all_day,
                               "calendar": feed["name"], "color": feed.get("color", COLOR)})
        except HTTPError as exc:
            errors.append(f"{feed['name']}: HTTP {exc.code}")
        except (URLError, OSError, ValueError, KeyError, TypeError, OverflowError) as exc:
            errors.append(f"{feed['name']}: {type(exc).__name__}")
    events.sort(key=lambda event: (event["start"], not event["allDay"], event["title"]))
    return {"events": events[:limit], "errors": errors, "configured": bool(feeds),
            "enabled": any(feed.get("enabled", True) for feed in feeds)}


def main():
    if len(sys.argv) > 1 and sys.argv[1] == "--configure":
        configure()
        return
    if len(sys.argv) > 1 and sys.argv[1] == "--refresh":
        refresh_widgets()
        return
    try:
        days = int(sys.argv[1]) if len(sys.argv) > 1 else 7
        limit = int(sys.argv[2]) if len(sys.argv) > 2 else 4
        if not 1 <= days <= 31 or not 1 <= limit <= 100:
            raise ValueError("Invalid calendar range.")
        result = read_events(load_feeds(), days, limit)
    except ImportError:
        result = {"events": [], "errors": ["Install python-recurring-ical-events"], "configured": False, "enabled": False}
    except (OSError, ValueError, json.JSONDecodeError) as exc:
        result = {"events": [], "errors": [f"Calendar unavailable: {type(exc).__name__}"], "configured": False, "enabled": False}
    print(json.dumps(result, ensure_ascii=False))


if __name__ == "__main__":
    main()
