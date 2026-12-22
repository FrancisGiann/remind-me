#!/usr/bin/env python3
"""Static contract checks for reminder notifications and alarm audio."""

from pathlib import Path
import re
import xml.etree.ElementTree as ET


ROOT = Path(__file__).resolve().parents[1]
STORE = ROOT / "android/app/src/main/kotlin/dev/giann/remind_me/ScheduleStore.kt"
SERVICE = ROOT / "android/app/src/main/kotlin/dev/giann/remind_me/AlarmAudioService.kt"
ACTIVITY = ROOT / "android/app/src/main/kotlin/dev/giann/remind_me/MainActivity.kt"
EDITOR = ROOT / "lib/editors.dart"
APP = ROOT / "lib/app.dart"
NATIVE = SERVICE.parent
MANIFEST = ROOT / "android/app/src/main/AndroidManifest.xml"


def main():
    store = STORE.read_text()
    service = SERVICE.read_text()
    activity = ACTIVITY.read_text()
    editor = EDITOR.read_text()
    app = APP.read_text()

    assert 'CHANNEL_REMINDERS = "reminders_v2"' in store
    assert 'CHANNEL_ALARM = "alarm_alerts_v2"' in store
    assert 'CHANNEL_ALARM_CONTROLS = "alarm_controls_v2"' in store
    assert '"reminders",' in store and '"alarm_alerts",' in store and '"alarm_controls",' in store
    assert 'NotificationManager.IMPORTANCE_HIGH, NotificationManager.IMPORTANCE_DEFAULT' in store
    assert 'setSound(null, null)' in store
    assert '"notificationChannels" to notificationChannelState(context)' in store
    assert 'Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS' in activity
    assert '"openNotificationChannelSettings"' in activity
    assert 'openNotificationChannelSettings(' in app

    reminder_delivery = store.split("private fun deliverReminder", 1)[1].split(
        "internal fun postRingingControls", 1
    )[0]
    assert 'Notification.PRIORITY_HIGH' in reminder_delivery
    assert 'Notification.DEFAULT_SOUND or android.app.Notification.DEFAULT_VIBRATE' in reminder_delivery
    assert 'scheduledType == TYPE_EXACT || scheduledType == TYPE_ALARM_CLOCK' in reminder_delivery
    assert 'exact && exactAllowed && exactDelivery' in reminder_delivery
    assert 'postFallbackAlarm(context, id, title, reason)' in reminder_delivery
    assert 'setCategory(android.app.Notification.CATEGORY_REMINDER)' in reminder_delivery

    assert 'manager.setAlarmClock(AlarmManager.AlarmClockInfo(spec.at, showIntent), pending)' in store
    assert 'manager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, spec.at, pending)' in store
    assert 'putExtra("scheduled_type", spec.deliveryType)' in store
    assert 'SCHEDULED_TYPES' in store

    assert 'MediaPlayer.create' not in service
    player_init = service.split("private fun startPlayerIfNeeded()", 1)[1].split(
        "private fun stopPlayer()", 1
    )[0]
    ordered_calls = [
        player_init.index("MediaPlayer()"),
        player_init.index("setAudioAttributes("),
        player_init.index("setDataSource(this, uri)"),
        player_init.index("prepare()"),
        player_init.index("start()"),
    ]
    assert ordered_calls == sorted(ordered_calls), "audio attributes must be set before prepare and start"
    assert 'RingtoneManager.TYPE_ALARM' in player_init
    assert 'candidate.release()' in player_init and 'current.release()' in service
    assert 'ScheduleStore.postRingingControls(this, id, title)' in service
    assert 'ScheduleStore.controlPosted(this, id)' in service
    assert 'ScheduleStore.postFallbackAlarm(this, id, title,' in service
    assert 'NotificationManager.IMPORTANCE_HIGH' in store

    manifest = ET.parse(MANIFEST).getroot()
    android = "{http://schemas.android.com/apk/res/android}"
    permissions = {p.get(android + "name") for p in manifest.findall("uses-permission")}
    assert "android.permission.USE_FULL_SCREEN_INTENT" in permissions
    assert "android.permission.PACKAGE_USAGE_STATS" in permissions
    assert "android.permission.QUERY_ALL_PACKAGES" not in permissions
    screen = next(a for a in manifest.findall("application/activity")
                  if a.get(android + "name") == ".RingingAlarmActivity")
    assert screen.get(android + "showWhenLocked") == "true"
    assert screen.get(android + "turnScreenOn") == "true"
    assert screen.get(android + "exported") == "false"
    controls = store.split("internal fun postRingingControls", 1)[1].split("fun controlPosted", 1)[0]
    assert "setContentIntent(screen)" in controls
    assert "setFullScreenIntent(screen, true)" in controls
    assert "fullScreenAllowed(context)" in controls
    assert 'actionIntent(context, "removed", id)' in controls
    assert '"dismiss", "removed" -> ScheduleStore.action' in store
    gate = store.split("internal fun controlsAvailable", 1)[1].split("fun alarmScreenIntent", 1)[0]
    assert "notificationsAllowed(context)" in gate
    assert "channel.importance" in gate and "isBlocked" in gate
    assert "manager.activeNotifications.any" in store
    assert "INTERRUPTION_FILTER_ALL" in service
    assert "MAX_RING_MS" in service and "POST_GRACE_MS" in service
    assert "START_NOT_STICKY" in service
    assert service.index("ScheduleStore.controlPosted(this, id)") < service.index("if (!startPlayerIfNeeded())")
    assert "session.confirmed" in service and "stopPlayer()" in service
    assert "canUseFullScreenIntent()" in store
    assert "ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT" in (NATIVE / "AlarmSettingsActivity.kt").read_text()
    assert "setShowWhenLocked(true)" in (NATIVE / "RingingAlarmActivity.kt").read_text()
    quiet = (NATIVE / "QuietMode.kt").read_text()
    assert "hasUsageAccess(context)" in quiet and "queryEvents(" in quiet
    assert "ApplicationInfo.CATEGORY_GAME" in quiet and "PACKAGES" in quiet
    assert "MANUAL" in quiet and "isKeyguardLocked" in quiet
    assert "QuietMode.isQuiet(context)" in reminder_delivery
    silent = store.split("internal fun postQuietAlarm", 1)[1].split("internal fun postFallbackAlarm", 1)[0]
    assert "setGroupAlertBehavior" in silent and "setFullScreenIntent" not in silent
    assert "openAlarmSettings" in activity and "alarm-settings" in app

    assert "widget.exactAllowed" in editor
    assert "Enable exact alarm access" in editor
    assert "Approximate timing uses a single audible alert on Android 12+" in editor
    assert "initial: initial" in app and "exactAllowed: _exactAllowed" in app

    assert not re.search(r"Notification\.Builder\(context, CHANNEL_REMINDERS\).*?IMPORTANCE_DEFAULT", store, re.S)
    print("Alarm contracts passed (full screen, control gate, bounded playback, quiet mode, fallback, settings).")


if __name__ == "__main__":
    main()
