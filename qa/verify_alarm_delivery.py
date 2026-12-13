#!/usr/bin/env python3
"""Static contract checks for reminder notifications and alarm audio."""

from pathlib import Path
import re


ROOT = Path(__file__).resolve().parents[1]
STORE = ROOT / "android/app/src/main/kotlin/dev/giann/remind_me/ScheduleStore.kt"
SERVICE = ROOT / "android/app/src/main/kotlin/dev/giann/remind_me/AlarmAudioService.kt"
ACTIVITY = ROOT / "android/app/src/main/kotlin/dev/giann/remind_me/MainActivity.kt"
EDITOR = ROOT / "lib/editors.dart"
APP = ROOT / "lib/app.dart"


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
    assert 'ScheduleStore.postFallbackAlarm(this, id, title, reason)' in service
    assert 'NotificationManager.IMPORTANCE_HIGH' in store

    assert "widget.exactAllowed" in editor
    assert "Enable exact alarm access" in editor
    assert "Approximate timing uses a single audible alert on Android 12+" in editor
    assert "initial: initial" in app and "exactAllowed: _exactAllowed" in app

    assert not re.search(r"Notification\.Builder\(context, CHANNEL_REMINDERS\).*?IMPORTANCE_DEFAULT", store, re.S)
    print("Alarm/notification contracts passed (heads-up, migration, exact gate, audio, fallback, settings).")


if __name__ == "__main__":
    main()
