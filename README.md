# Remind Me

An offline-first Android reminder app built with Flutter and the Android SDK. Reminder data is stored on-device in private app storage. Android owns alarm delivery, notifications, reboot recovery, and the home-screen widget, so ordinary reminders do not depend on the Flutter screen staying open.

## Build

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

The APK is written to `build/app/outputs/flutter-apk/app-release.apk`. The generated Android Gradle configuration signs local release builds with the debug key for sideloading. Set up a private release key before publishing to an app store.

## Reminder behavior

- First launch shows a short setup screen. Android's notification permission is requested only after the user taps the notification opt-in; setup can be skipped and resumed later from the in-app notification banner. Existing reminders and dates stay saved when an older installation receives this setup screen. Exact-alarm access remains a just-in-time choice when an exact reminder cannot be scheduled.
- New reminders use a two-step timing and delivery flow. Advanced timing and active-hours options start collapsed; editing an existing reminder keeps its full form available.
- Intervals are custom values from 5 minutes to 365 days. Their cadence stays anchored to the chosen start instant. An optional end date is an inclusive local calendar day; after that day there are no more deliveries. Active hours are checked using the device’s current local time; the start is included and the end is excluded. Windows that cross midnight are supported. Occurrences outside the window are skipped without moving the cadence anchor.
- Notification delivery is the default. Alarm delivery uses an actionable Android alarm notification and a native lock-screen alarm screen. Android can show an expanded notification while the phone is unlocked. Full-screen access is managed under Settings → Full-screen alarms and quiet mode. Notification taps open the alarm screen. Snooze repeats after 10 minutes and still obeys the reminder’s active-hours window.
- Continuous alarm audio requires a visible control notification. The app checks notification permission, channel and group availability, and Android's interruption filter before playing. It stops when controls disappear or after two minutes. Android can suppress or delay notifications and full-screen presentation based on system settings and device policy.
- Settings → Full-screen alarms and quiet mode offers a manual quiet switch and optional game detection. Game detection requires Usage Access and checks foreground app events when an alarm is due. Android's game category and apps selected by the user are supported. Unclassified games, split screen, missing events, or revoked access can prevent detection. Manual quiet mode remains on until switched off. Quiet alarms use a silent, low-priority notification without a full-screen intent.
- Exact timing is optional. If Android denies or revokes exact-alarm access, exact reminders are left unscheduled. Remind Me asks whether to use approximate timing or leave those reminders paused. It never silently changes exact schedules to approximate ones.
- Android 12 and newer restrict starting foreground services from background inexact alarms. In that case an alarm reminder uses a high-priority alarm notification with sound and controls; Android may prevent looping background audio. The editor describes this before the user saves an approximate alarm. Notification permission and notification-channel settings can also prevent visible or audible alerts.
- Reminder cadence is based on elapsed time from the saved start instant. When the device clock or time zone changes, Android reschedules pending alarms; active-hour checks then use the new local clock.

## Dates and calendar rules

Events can be one-time, monthly, or yearly, and all-day or timed. Timed events show remaining days until their date, then hours and minutes for events today. All-day events show “Today” on their date. Optional advance alerts can be set from 1 minute to 365 days before each occurrence.

Recurring events keep their original calendar day as the anchor. A monthly event anchored on the 31st uses the last day of any shorter month, then returns to the 31st when available. A Feb 29 yearly event uses Feb 28 in non-leap years and returns to Feb 29 in leap years. Event dates and times are saved as local wall-clock values so a time-zone change retains the intended calendar date and local time.

## Home-screen widget

The Android widget displays the next deliverable active reminder and next upcoming event in compact 2×2, wide 4×2, and expanded 4×3 layouts. It uses supported `RemoteViews` widgets and `Chronometer` countdowns, which Android home-screen hosts can update without waking the app each second. Timed event days show days remaining; on the event date the widget switches to a live countdown. All-day events show “Today” on their date. Launcher hosts can throttle or pause widget updates, so countdown display precision depends on the host. Daily, event-transition, reminder delivery, schedule edit, boot, clock, and time-zone refreshes update the saved schedule view.

## Validation and visual evidence

Flutter tests cover anchored interval skipping, inclusive end dates, legacy schedule migration, local-date/DST behavior, short-month clamping, leap-day recurrence, event countdown labels, end-date editing/removal/status, onboarding permission recovery, and narrow layouts with large text. `flutter analyze` passes. `python3 qa/verify_widget_remoteviews.py` checks all widget layout view types, IDs, provider sizes, and responsive/fallback contracts. The current release APK targets ARM64 and uses the generated Android debug signing key for sideloading. Android runtime/widget-host verification was unavailable because the temporary API 35 emulator exited during boot; `qa/evidence/` contains earlier screenshots. Alarm audio and launcher-specific widget rendering still need a device check.
