#!/usr/bin/env python3
"""
Fetch next event from a Google Calendar private iCal feed URL.

Usage:
  fetch_calendar.py fetch --ics-url URL [--max-title N]

Output (one JSON line):
  {"title": "...", "time_label": "in 15m", "url": "https://..."}  — next event found
  {}                                                                 — no upcoming events
  {"error": "..."}                                                   — error

The iCal URL can be found in Google Calendar:
  Settings → [your calendar] → "Secret address in iCal format"
"""

import argparse
import json
import sys
import urllib.request
import urllib.error
from datetime import datetime, timezone, timedelta, date


def format_time_label(event_dt: datetime) -> str:
    now = datetime.now(timezone.utc)
    diff_seconds = int((event_dt - now).total_seconds())

    if diff_seconds < -60:
        return f"started {abs(diff_seconds) // 60}m ago"
    elif diff_seconds < 0:
        return "starting now"
    elif diff_seconds < 60:
        return "in <1m"
    elif diff_seconds < 3600:
        return f"in {diff_seconds // 60}m"
    elif diff_seconds < 86400:
        h, m = diff_seconds // 3600, (diff_seconds % 3600) // 60
        return f"in {h}h {m}m" if m else f"in {h}h"
    else:
        local_dt = event_dt.astimezone()
        today = datetime.now().date()
        if local_dt.date() == today:
            return local_dt.strftime("at %H:%M")
        elif (local_dt.date() - today).days == 1:
            return local_dt.strftime("tomorrow %H:%M")
        else:
            return local_dt.strftime("%b %-d %H:%M")


def get_meeting_url(event) -> str:
    # Try LOCATION first (most common for Zoom/Teams/Meet links)
    loc = str(event.get("location") or "")
    if loc.startswith("http://") or loc.startswith("https://"):
        return loc

    # Try DESCRIPTION for URL-like content
    desc = str(event.get("description") or "")
    for word in desc.split():
        if word.startswith("https://meet.google.com/") or \
           word.startswith("https://zoom.us/") or \
           word.startswith("https://teams.microsoft.com/"):
            return word.rstrip(".,;)")

    return ""


def truncate(text: str, max_len: int) -> str:
    text = str(text)
    return text if len(text) <= max_len else text[:max_len - 1] + "\u2026"


def to_utc(dt) -> datetime:
    """Ensure datetime is UTC-aware."""
    if isinstance(dt, datetime):
        if dt.tzinfo is None:
            return dt.replace(tzinfo=timezone.utc)
        return dt.astimezone(timezone.utc)
    if isinstance(dt, date):
        # All-day event: treat as start of that day in local time
        return datetime(dt.year, dt.month, dt.day, tzinfo=timezone.utc)
    return None


def cmd_fetch(ics_url: str, max_title: int):
    try:
        import icalendar
        import recurring_ical_events
    except ImportError:
        print(json.dumps({"error": "icalendar not installed. Run: python3 -m pip install --user icalendar recurring-ical-events"}))
        return

    try:
        req = urllib.request.Request(ics_url, headers={"User-Agent": "next-meeting-noctalia/1.0"})
        with urllib.request.urlopen(req, timeout=10) as resp:
            ics_data = resp.read()
    except urllib.error.URLError as e:
        print(json.dumps({"error": f"Failed to fetch calendar: {e}"}))
        return
    except Exception as e:
        print(json.dumps({"error": str(e)}))
        return

    try:
        cal = icalendar.Calendar.from_ical(ics_data)
    except Exception as e:
        print(json.dumps({"error": f"Failed to parse calendar: {e}"}))
        return

    now = datetime.now(timezone.utc)
    window_end = now + timedelta(hours=24)

    try:
        events = recurring_ical_events.of(cal).between(now, window_end)
    except Exception as e:
        print(json.dumps({"error": f"Failed to expand events: {e}"}))
        return

    # Sort by start time, find first event that hasn't ended yet
    def event_start(ev):
        dt = ev.get("dtstart")
        return to_utc(dt.dt) if dt else datetime.max.replace(tzinfo=timezone.utc)

    events = sorted(events, key=event_start)

    next_event = None
    next_start = None

    for event in events:
        dtstart = event.get("dtstart")
        dtend = event.get("dtend")
        if not dtstart:
            continue

        start = to_utc(dtstart.dt)
        end = to_utc(dtend.dt) if dtend else start + timedelta(hours=1)

        if end is None or end < now:
            continue  # Already ended

        next_event = event
        next_start = start
        break

    if not next_event:
        print(json.dumps({}))
        return

    title = truncate(next_event.get("summary") or "Untitled", max_title)
    url = get_meeting_url(next_event)
    output = {"title": title, "url": url}

    if next_start and isinstance(next_event.get("dtstart").dt, datetime):
        output["start_ts"] = int(next_start.timestamp())

    print(json.dumps(output))


def main():
    parser = argparse.ArgumentParser()
    sub = parser.add_subparsers(dest="command")

    p_fetch = sub.add_parser("fetch")
    p_fetch.add_argument("--ics-url", required=True)
    p_fetch.add_argument("--max-title", type=int, default=30)

    args = parser.parse_args()

    if args.command == "fetch":
        cmd_fetch(args.ics_url, args.max_title)
    else:
        parser.print_help()
        sys.exit(1)


if __name__ == "__main__":
    main()
