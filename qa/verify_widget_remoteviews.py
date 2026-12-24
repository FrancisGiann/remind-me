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
    "combined": ("reminder_widget_info", "reminder_widget", "At a Glance", 4, "240dp"),
    "reminder": ("next_reminder_widget_info", "next_reminder_widget", "Next Reminder", 2, "120dp"),
    "event": ("event_widget_info", "event_widget", "Event Countdown", 2, "120dp"),
}
REQUIRED_IDS = {
    "combined": {
        "combined_reminder_time", "combined_reminder_title", "combined_reminder_detail",
        "combined_event_countdown", "combined_event_today_countdown",
        "combined_event_title", "combined_event_detail",
    },
    "reminder": {"next_reminder_time", "next_reminder_title", "next_reminder_detail"},
    "event": {"event_countdown", "event_today_countdown", "event_title", "event_detail"},
    "empty": {"widget_empty_label", "widget_empty_title", "widget_empty_detail", "widget_empty_icon"},
}
SUPPORTED = {"LinearLayout", "RelativeLayout", "FrameLayout", "TextView", "ImageView", "Chronometer"}
TEXT_COLORS = {"#24211c", "#625846"}


def identifier(element):
    return (element.get(ANDROID + "id") or "").rsplit("/", 1)[-1]


def validate_top_and_footer(container, header_id, hero_id, title_id, footer_id, compact=False):
    children = list(container)
    positions = {identifier(child): i for i, child in enumerate(children) if identifier(child)}
    assert header_id in positions and title_id in positions and footer_id in positions
    assert positions[header_id] < positions[title_id] < positions[footer_id]
    if hero_id:
        # In the smallest combined rows the hero shares the header.
        hero_position = positions.get(hero_id, positions[header_id])
        assert positions[header_id] <= hero_position < positions[title_id]
    if not (compact and footer_id.startswith("combined_")):
        assert container.get(ANDROID + "gravity") == "top"
        flexible_id = hero_id or title_id
        flexible = children[positions[flexible_id]]
        assert flexible.get(ANDROID + "layout_height") == "0dp"
        assert flexible.get(ANDROID + "layout_weight") == "1"
        assert flexible.get(ANDROID + "gravity") == "center_vertical"
    else:
        # Compact combined rows omit metadata and use the title as their footer.
        assert children[positions[footer_id]].get(ANDROID + "visibility") == "gone"


def validate_layout(kind, name):
    path = RES / "layout" / f"{name}.xml"
    root = ET.parse(path).getroot()
    ids = {}
    for element in root.iter():
        assert element.tag in SUPPORTED, f"{name}: unsupported {element.tag}"
        view_id = element.get(ANDROID + "id")
        if view_id:
            key = view_id.rsplit("/", 1)[-1]
            assert key not in ids, f"{name}: duplicate {key}"
            ids[key] = element.tag
        color = element.get(ANDROID + "textColor")
        if color:
            assert color.lower() in TEXT_COLORS, f"{name}: unexpected text color {color}"
        if element is not root:
            assert element.get(ANDROID + "background") is None, f"{name}: unexpected inset"
    assert ids.get("widget_root") == "LinearLayout", name
    assert REQUIRED_IDS[kind] <= ids.keys(), f"{name}: missing {REQUIRED_IDS[kind] - ids.keys()}"
    assert root.get(ANDROID + "background") == "@drawable/widget_background", name
    if kind in ("combined", "event"):
        chrono = "combined_event_today_countdown" if kind == "combined" else "event_today_countdown"
        assert ids[chrono] == "Chronometer", name
    if kind == "event":
        elements = {identifier(element): element for element in root.iter() if identifier(element)}
        for key in ("event_countdown", "event_today_countdown"):
            headline = elements[key]
            assert headline.get(ANDROID + "fontFamily") == "sans-serif-black", name
            assert headline.get(ANDROID + "autoSizeTextType") == "uniform", name
            assert int(headline.get(ANDROID + "autoSizeMaxTextSize").removesuffix("sp")) >= 60, name
            assert int(headline.get(ANDROID + "autoSizeMinTextSize").removesuffix("sp")) <= 24, name
        assert int(root.get(ANDROID + "paddingTop").removesuffix("dp")) > 9, name
        assert int(root.get(ANDROID + "paddingBottom").removesuffix("dp")) > 9, name
        assert root.get(ANDROID + "padding") is None, name
        assert root.get(ANDROID + "paddingStart") and root.get(ANDROID + "paddingEnd"), name
    if kind != "empty":
        assert any(element.tag == "ImageView" for element in root.iter()), f"{name}: missing motif"
    if kind in ("reminder", "event"):
        prefix = "next_reminder" if kind == "reminder" else "event"
        hero = prefix + ("_time" if kind == "reminder" else "_countdown")
        validate_top_and_footer(root, "widget_header", hero, prefix + "_title", prefix + "_detail",
                                compact=name.endswith("_compact"))
    if kind == "combined":
        for prefix, hero in (("combined_reminder", "combined_reminder_time"),
                             ("combined_event", "combined_event_countdown")):
            header = next(element for element in root.iter() if identifier(element) == prefix + "_header")
            panel = next(element for element in root.iter() if header in list(element))
            validate_top_and_footer(panel, prefix + "_header", hero, prefix + "_title",
                                    prefix + "_detail", compact=name.endswith("_compact"))
    if kind == "empty":
        validate_top_and_footer(root, "widget_header", None, "widget_empty_title", "widget_empty_detail",
                                compact=name.endswith("_compact"))


def main():
    for kind, (info, prefix, label, target_width, min_width) in PROVIDERS.items():
        for suffix in ("", "_compact", "_tall", "_wide"):
            validate_layout(kind, prefix + suffix)
        provider = ET.parse(RES / "xml" / f"{info}.xml").getroot()
        expected = {
            "targetCellWidth": str(target_width), "targetCellHeight": "2",
            "minWidth": min_width, "minResizeWidth": "120dp", "minHeight": "110dp",
            "minResizeHeight": "110dp", "resizeMode": "horizontal|vertical",
        }
        for key, value in expected.items():
            assert provider.get(ANDROID + key) == value, f"{info}: {key}"
        assert provider.get(ANDROID + "initialLayout").startswith(f"@layout/{prefix}")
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
        '"Today · All day"', '"Today · $time"', '"No alerts remaining"',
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
