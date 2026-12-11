#!/usr/bin/env python3
"""Static contract checks for the native RemoteViews widget resources."""

from pathlib import Path
import re
import xml.etree.ElementTree as ET


ROOT = Path(__file__).resolve().parents[1]
RES = ROOT / "android/app/src/main/res"
PROVIDER = RES / "xml/reminder_widget_info.xml"
KOTLIN = ROOT / "android/app/src/main/kotlin/dev/giann/remind_me/ReminderWidgetProvider.kt"
LAYOUTS = {
    "compact": RES / "layout/reminder_widget_compact.xml",
    "wide": RES / "layout/reminder_widget_wide.xml",
    "expanded": RES / "layout/reminder_widget.xml",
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
    "widget_root",
    "reminder_title",
    "reminder_detail",
    "reminder_countdown",
    "event_title",
    "event_detail",
    "event_countdown",
    "event_today_countdown",
}


def resource_id(value):
    return value.rsplit("/", 1)[-1] if value else ""


def validate_layout(name, path):
    root = ET.parse(path).getroot()
    types = {element.tag.rsplit("}", 1)[-1] for element in root.iter()}
    unsupported = types - SUPPORTED_VIEWS
    assert not unsupported, f"{name} has unsupported RemoteViews types: {sorted(unsupported)}"
    ids = {
        resource_id(element.attrib.get(ANDROID + "id"))
        for element in root.iter()
        if element.attrib.get(ANDROID + "id")
    }
    assert REQUIRED_IDS <= ids, f"{name} is missing IDs: {sorted(REQUIRED_IDS - ids)}"
    countdown_types = {
        resource_id(element.attrib.get(ANDROID + "id")): element.tag.rsplit("}", 1)[-1]
        for element in root.iter()
        if element.attrib.get(ANDROID + "id")
    }
    assert countdown_types["reminder_countdown"] == "Chronometer"
    assert countdown_types["event_today_countdown"] == "Chronometer"
    assert countdown_types["event_countdown"] == "TextView"


def main():
    for name, path in LAYOUTS.items():
        validate_layout(name, path)

    provider = ET.parse(PROVIDER).getroot()
    assert provider.attrib[ANDROID + "targetCellWidth"] == "2"
    assert provider.attrib[ANDROID + "targetCellHeight"] == "2"
    assert provider.attrib[ANDROID + "minWidth"] == "120dp"
    assert provider.attrib[ANDROID + "minResizeWidth"] == "120dp"
    assert provider.attrib[ANDROID + "minHeight"] == "110dp"
    assert provider.attrib[ANDROID + "minResizeHeight"] == "110dp"
    assert provider.attrib[ANDROID + "resizeMode"] == "horizontal|vertical"
    assert provider.attrib[ANDROID + "initialLayout"] == "@layout/reminder_widget_compact"

    source = KOTLIN.read_text()
    for dimension in ("SizeF(120f, 110f)", "SizeF(240f, 110f)", "SizeF(240f, 180f)"):
        assert dimension in source, f"responsive mapping is missing {dimension}"
    for required in (
        "RemoteViews(layouts)",
        "onAppWidgetOptionsChanged",
        "OPTION_APPWIDGET_MIN_WIDTH",
        "OPTION_APPWIDGET_MIN_HEIGHT",
        "setOnClickPendingIntent(R.id.widget_root",
        "views.setChronometer(viewId",
        'eventCountdown = if (days == 0) "Today" else "$days days left"',
        'eventCountdown = "$days days left"',
        '"%s today"',
    ):
        assert required in source, f"widget source contract missing {required}"
    assert not re.search(r"<\s*View(?:\s|>)", "\n".join(path.read_text() for path in LAYOUTS.values()))
    print("RemoteViews layout/provider contracts passed (compact, wide, expanded).")


if __name__ == "__main__":
    main()
