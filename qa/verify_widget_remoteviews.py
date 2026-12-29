#!/usr/bin/env python3
"""Static contracts for responsive native widgets and schedule-backed routing."""

from pathlib import Path
import re
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
RES = ROOT / "android/app/src/main/res"
MANIFEST = ROOT / "android/app/src/main/AndroidManifest.xml"
KOTLIN = ROOT / "android/app/src/main/kotlin/dev/giann/remind_me/ReminderWidgetProvider.kt"
ANDROID = "{http://schemas.android.com/apk/res/android}"
PROVIDERS = {
    "combined": ("reminder_widget_info", "reminder_widget", "At a Glance", 2, "120dp"),
    "reminder": ("next_reminder_widget_info", "next_reminder_widget", "Next Reminder", 2, "120dp"),
    "event": ("event_widget_info", "event_widget", "Event Countdown", 2, "120dp"),
}
REQUIRED_IDS = {
    "combined": {
        "combined_reminder_time", "combined_reminder_title", "combined_reminder_header",
        "combined_event_countdown", "combined_event_today_countdown",
        "combined_event_title", "combined_event_header",
    },
    "reminder": {"next_reminder_time", "next_reminder_title", "next_reminder_detail",
                 "next_reminder_relative", "widget_header"},
    "event": {"event_countdown", "event_today_countdown", "event_title", "event_detail",
              "event_month", "event_day", "event_weekday", "widget_header"},
    "empty": {"widget_empty_label", "widget_empty_title", "widget_empty_detail", "widget_empty_icon"},
}
SUPPORTED = {"LinearLayout", "RelativeLayout", "FrameLayout", "TextView", "ImageView", "Chronometer"}
TEXT_COLORS = {"#24211c", "#625846"}


def identifier(element):
    return (element.get(ANDROID + "id") or "").rsplit("/", 1)[-1]


def validate_layout(kind, name):
    root = ET.parse(RES / "layout" / f"{name}.xml").getroot()
    elements = {}
    for element in root.iter():
        assert element.tag in SUPPORTED, f"{name}: unsupported {element.tag}"
        key = identifier(element)
        if key:
            assert key not in elements, f"{name}: duplicate {key}"
            elements[key] = element
        color = element.get(ANDROID + "textColor")
        if color:
            assert color.lower() in TEXT_COLORS, f"{name}: unexpected text color {color}"
    assert REQUIRED_IDS[kind] <= elements.keys(), f"{name}: missing {REQUIRED_IDS[kind] - elements.keys()}"
    assert elements["widget_root"] is root
    assert root.get(ANDROID + "background") == "@drawable/widget_background", name
    if kind in ("reminder", "event"):
        assert root.tag == "FrameLayout" and root.get(ANDROID + "clipToOutline") == "true", name
        assert any(e.get(ANDROID + "src") == "@drawable/widget_corner_curve" for e in root.iter()), name
    if kind == "reminder":
        assert elements["next_reminder_relative"].get(ANDROID + "background") == "@drawable/widget_pill"
        header_label = next(e for e in elements["widget_header"] if e.tag == "TextView")
        assert header_label.get(ANDROID + "autoSizeTextType") == "uniform", name
        if name.endswith(("_compact", "_tall")):
            assert header_label.get(ANDROID + "text") == "REMINDER", name
        hero = elements["next_reminder_time"]
    elif kind == "event":
        assert elements["event_today_countdown"].tag == "Chronometer"
        tile = next(e for e in root.iter() if e.get(ANDROID + "background") == "@drawable/widget_date_tile")
        assert {"event_month", "event_day"} <= {identifier(e) for e in tile.iter()}
        hero = elements["event_countdown"]
        assert hero.get(ANDROID + "fontFamily") == "sans-serif-black"
    elif kind == "combined":
        assert root.tag == "LinearLayout" and root.get(ANDROID + "clipToOutline") == "true", name
        event, reminder = list(root)
        assert reminder.get(ANDROID + "background") == "@drawable/widget_oat", name
        assert {"combined_event_countdown", "combined_event_title"} <= {identifier(e) for e in event.iter()}
        assert {"combined_reminder_time", "combined_reminder_title"} <= {identifier(e) for e in reminder.iter()}
        assert elements["combined_event_today_countdown"].tag == "Chronometer"
        hero = elements["combined_event_countdown"]
    else:
        assert root.tag == "LinearLayout"
        return
    assert hero.get(ANDROID + "autoSizeTextType") == "uniform", name
    assert int(hero.get(ANDROID + "autoSizeMinTextSize").removesuffix("sp")) <= 20, name
    assert int(hero.get(ANDROID + "autoSizeMaxTextSize").removesuffix("sp")) >= 40, name


def main():
    for kind, (info, prefix, label, target_width, min_width) in PROVIDERS.items():
        for suffix in ("", "_compact", "_tall", "_wide") + (("_standard",) if kind == "combined" else ()):
            validate_layout(kind, prefix + suffix)
        provider = ET.parse(RES / "xml" / f"{info}.xml").getroot()
        expected = {
            "targetCellWidth": str(target_width), "targetCellHeight": "2",
            "minWidth": min_width, "minResizeWidth": "120dp", "minHeight": "110dp",
            "minResizeHeight": "110dp", "resizeMode": "none",
        }
        for key, value in expected.items():
            assert provider.get(ANDROID + key) == value, f"{info}: {key}"
        assert provider.get(ANDROID + "initialLayout") == f"@layout/{prefix}_compact"
        assert label in (RES / "values/strings.xml").read_text()
    for name in ("widget_empty", "widget_empty_compact", "widget_empty_wide"):
        validate_layout("empty", name)

    background = ET.parse(RES / "drawable/widget_background.xml").getroot()
    assert background.find("solid").get(ANDROID + "color") == "#FFFCF6"
    assert background.find("stroke") is None
    source = KOTLIN.read_text()
    manifest = MANIFEST.read_text()
    for size in ("SizeF(120f, 110f)", "SizeF(120f, 240f)", "SizeF(240f, 110f)", "SizeF(240f, 180f)"):
        assert size in source, f"missing responsive size {size}"
    assert "SizeF(120f, 180f)" in source

    # The four combined states must route to actual content or an empty card.
    combined = source.split("fun combinedViews(", 1)[1].split("fun nextReminderViews(", 1)[0]
    routes = [
        r"reminder\.content != null && event != null ->\s*buildCombined\(",
        r"event != null -> buildEvent\(context, eventLayout\(size\), event\)",
        r"reminder\.content != null ->\s*buildNextReminder\(",
        r"else -> buildEmpty\(context, size, combinedEmpty\(reminder\.empty\)\)",
    ]
    positions = []
    for route in routes:
        match = re.search(route, combined)
        assert match, f"missing combined route {route}"
        positions.append(match.start())
    assert positions == sorted(positions), "combined routes must prioritize both items"

    for required in (
        "ScheduleStore.nextReminderAt(item, now)", "ScheduleStore.nextEventAt(item, now)",
        'item.optBoolean("exact", false) && !exactAllowed', "return ReminderState(null, empty)",
        "fun nextReminderViews(", "fun eventViews(", "setTodayCountdown(",
        'views.setChronometer(chronometerId, base, "%s", true)',
        "views.setChronometerCountDown(chronometerId, true)",
        'days == 0 -> "Today"', 'days == 1 -> "1 day"', 'else -> "$days days"',
        'title = eventTitle', "RelativeSizeSpan(", "StyleSpan(Typeface.BOLD)",
        'TypefaceSpan("sans-serif-black")', "0.55f",
        "headline(reminder.time, isTime = true)", "headline(event.countdown)",
        'todayAt = eventAt!!.takeIf { !allDay && days == 0 && it > now }',
        '"Tonight"', '"Tomorrow"', '"All day"', '"No alerts remaining"',
        "DateFormat.getTimeFormat(context)", "R.id.event_weekday", "R.id.next_reminder_relative",
        '"Open the app to review this reminder."', "scheduleNextEventRefresh(context)",
        "consider(ScheduleStore.nextReminderAt(reminder, now))",
        "views.setOnClickPendingIntent(rootId, intent)",
    ):
        assert required in source, f"missing widget contract {required}"
    for component in (".ReminderWidgetProvider", ".NextReminderWidgetProvider", ".EventCountdownWidgetProvider"):
        assert component in manifest, f"missing provider {component}"
    for component in ("ReminderWidgetProvider", "NextReminderWidgetProvider", "EventCountdownWidgetProvider"):
        assert f"{component}::class.java" in source
    print("RemoteViews contracts passed for all content routes and responsive sizes.")


if __name__ == "__main__":
    main()
