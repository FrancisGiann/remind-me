#!/usr/bin/env python3
"""Static contract checks for the three native RemoteViews widgets."""

from pathlib import Path
import re
import xml.etree.ElementTree as ET


ROOT = Path(__file__).resolve().parents[1]
RES = ROOT / "android/app/src/main/res"
MANIFEST = ROOT / "android/app/src/main/AndroidManifest.xml"
KOTLIN = ROOT / "android/app/src/main/kotlin/dev/giann/remind_me/ReminderWidgetProvider.kt"
PROVIDERS = {
    "combined": (RES / "xml/reminder_widget_info.xml", "reminder_widget", "At a Glance", 4, "240dp"),
    "reminder": (RES / "xml/next_reminder_widget_info.xml", "next_reminder_widget", "Next Reminder", 2, "120dp"),
    "event": (RES / "xml/event_widget_info.xml", "event_widget", "Event Countdown", 2, "120dp"),
}
LAYOUTS = {
    "combined": {
        "compact": RES / "layout/reminder_widget_compact.xml",
        "tall": RES / "layout/reminder_widget_tall.xml",
        "wide": RES / "layout/reminder_widget_wide.xml",
        "expanded": RES / "layout/reminder_widget.xml",
    },
    "reminder": {
        "compact": RES / "layout/next_reminder_widget_compact.xml",
        "tall": RES / "layout/next_reminder_widget_tall.xml",
        "wide": RES / "layout/next_reminder_widget_wide.xml",
        "expanded": RES / "layout/next_reminder_widget.xml",
    },
    "event": {
        "compact": RES / "layout/event_widget_compact.xml",
        "tall": RES / "layout/event_widget_tall.xml",
        "wide": RES / "layout/event_widget_wide.xml",
        "expanded": RES / "layout/event_widget.xml",
    },
}
ANDROID = "{http://schemas.android.com/apk/res/android}"
SUPPORTED_VIEWS = {
    "LinearLayout",
    "RelativeLayout",
    "FrameLayout",
    "TextView",
    "ImageView",
    "Button",
    "Chronometer",
    "ProgressBar",
    "ListView",
    "GridView",
    "StackView",
    "AdapterViewFlipper",
    "ViewStub",
}
REQUIRED_IDS = {
    "combined": {
        "widget_root",
        "combined_reminder_time",
        "combined_reminder_title",
        "combined_reminder_detail",
        "combined_event_countdown",
        "combined_event_today_countdown",
        "combined_event_title",
        "combined_event_detail",
    },
    "reminder": {
        "widget_root",
        "next_reminder_time",
        "next_reminder_title",
        "next_reminder_detail",
    },
    "event": {"widget_root", "event_countdown", "event_today_countdown", "event_title", "event_detail"},
}


def resource_id(value):
    return value.rsplit("/", 1)[-1] if value else ""


def validate_layout(widget, name, path):
    root = ET.parse(path).getroot()
    types = {element.tag.rsplit("}", 1)[-1] for element in root.iter()}
    unsupported = types - SUPPORTED_VIEWS
    assert not unsupported, f"{widget}/{name} has unsupported RemoteViews types: {sorted(unsupported)}"
    ids = {
        resource_id(element.attrib.get(ANDROID + "id"))
        for element in root.iter()
        if element.attrib.get(ANDROID + "id")
    }
    missing = REQUIRED_IDS[widget] - ids
    assert not missing, f"{widget}/{name} is missing IDs: {sorted(missing)}"
    assert "widget_root" in ids, f"{widget}/{name} has no tappable root"
    expected_background = "@drawable/widget_background"
    assert root.attrib.get(ANDROID + "background") == expected_background
    for element in root.iter():
        text_color = element.attrib.get(ANDROID + "textColor")
        if text_color:
            assert text_color.lower() in {"#141816", "#626965"}, f"{widget}/{name} uses a non-neutral text color: {text_color}"
        background_color = element.attrib.get(ANDROID + "background")
        if background_color and background_color.startswith("#"):
            assert background_color.lower() == "#dfe3e0", f"{widget}/{name} uses a non-neutral divider: {background_color}"
    view_types = {
        resource_id(element.attrib.get(ANDROID + "id")): element.tag.rsplit("}", 1)[-1]
        for element in root.iter()
        if element.attrib.get(ANDROID + "id")
    }
    if widget == "combined":
        assert view_types["combined_event_today_countdown"] == "Chronometer"
    if widget == "event":
        assert view_types["event_today_countdown"] == "Chronometer"


def main():
    for widget, layouts in LAYOUTS.items():
        for name, path in layouts.items():
            validate_layout(widget, name, path)

    root = ET.parse(RES / "drawable/widget_background.xml").getroot()
    solid = next(element for element in root if element.tag.rsplit("}", 1)[-1] == "solid")
    assert solid.attrib[ANDROID + "color"] == "#FFFFFF"

    for widget, (path, initial_prefix, label, target_width, min_width) in PROVIDERS.items():
        provider = ET.parse(path).getroot()
        assert provider.attrib[ANDROID + "targetCellWidth"] == str(target_width)
        assert provider.attrib[ANDROID + "targetCellHeight"] == "2"
        assert provider.attrib[ANDROID + "minWidth"] == min_width
        assert provider.attrib[ANDROID + "minResizeWidth"] == "120dp"
        assert provider.attrib[ANDROID + "minHeight"] == "110dp"
        assert provider.attrib[ANDROID + "minResizeHeight"] == "110dp"
        assert provider.attrib[ANDROID + "resizeMode"] == "horizontal|vertical"
        assert provider.attrib[ANDROID + "initialLayout"].startswith(f"@layout/{initial_prefix}")
        assert label in (ROOT / "android/app/src/main/res/values/strings.xml").read_text()

    source = KOTLIN.read_text()
    manifest = MANIFEST.read_text()
    for dimension in (
        "SizeF(120f, 110f)",
        "SizeF(120f, 240f)",
        "SizeF(240f, 110f)",
        "SizeF(240f, 180f)",
    ):
        assert source.count(dimension) >= 3, f"responsive mapping is missing from one widget: {dimension}"
    for required in (
        "RemoteViews(",
        "onAppWidgetOptionsChanged",
        "OPTION_APPWIDGET_MIN_WIDTH",
        "OPTION_APPWIDGET_MIN_HEIGHT",
        "views.setOnClickPendingIntent(rootId, intent)",
        "views.setChronometer(chronometerId, base, \"%s\", true)",
        "views.setChronometerCountDown(chronometerId, true)",
        'days == 0 -> "Today"',
        'days == 1 -> "1 day"',
        'else -> "$days days"',
        'title = if (allDay && days == 0) eventTitle else "until $eventTitle"',
        'todayAt = eventAt!!.takeIf { !allDay && days == 0 && it > now }',
        '"Today · All day"',
        '"Today · $time"',
        '"All done"',
        '"No alerts remaining"',
        '"Tap to review this reminder."',
    ):
        assert required in source, f"widget source contract missing {required}"
    for component in (
        ".ReminderWidgetProvider",
        ".NextReminderWidgetProvider",
        ".EventCountdownWidgetProvider",
    ):
        assert component in manifest, f"manifest does not register {component}"
    assert "NextReminderWidgetProvider::class.java" in source
    assert "EventCountdownWidgetProvider::class.java" in source
    assert not re.search(r"<\s*View(?:\s|>)", "\n".join(path.read_text() for paths in LAYOUTS.values() for path in paths.values()))
    print("RemoteViews contracts passed (At a Glance, Next Reminder, Event Countdown; compact, tall, wide, expanded).")


if __name__ == "__main__":
    main()
