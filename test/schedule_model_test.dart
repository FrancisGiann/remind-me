import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:remind_me/models.dart';

void main() {
  group('reminder cadence', () {
    test('skips outside active hours and preserves the start anchor', () {
      final item = Reminder(
        id: 'stretch',
        title: 'Stretch',
        intervalMinutes: 5 * 60,
        startAt: DateTime(2026, 1, 1, 8),
        mode: ReminderMode.notification,
        exact: false,
        activeHours: true,
        windowStartMinute: 9 * 60,
        windowEndMinute: 18 * 60,
        active: true,
      );

      expect(item.nextAt(DateTime(2026, 1, 1, 16)), DateTime(2026, 1, 2, 9));
      expect(item.nextAt(DateTime(2026, 1, 1, 12)), DateTime(2026, 1, 1, 13));
    });

    test('an inclusive same-day end still allows same-day occurrences', () {
      final item = Reminder(
        id: 'course',
        title: 'Reminder course',
        intervalMinutes: 2 * 60,
        startAt: DateTime(2026, 6, 1, 8),
        endDate: DateTime(2026, 6, 1),
        mode: ReminderMode.notification,
        exact: false,
        activeHours: false,
        windowStartMinute: 480,
        windowEndMinute: 1320,
        active: true,
      );

      expect(item.nextAt(DateTime(2026, 6, 1, 7)), DateTime(2026, 6, 1, 8));
      expect(item.nextAt(DateTime(2026, 6, 1, 8, 1)), DateTime(2026, 6, 1, 10));
      expect(item.nextAt(DateTime(2026, 6, 1, 23)), isNull);
    });

    test('last date is eligible and the next calendar date is not', () {
      final item = Reminder(
        id: 'course',
        title: 'Reminder course',
        intervalMinutes: 12 * 60,
        startAt: DateTime(2026, 6, 1, 8),
        endDate: DateTime(2026, 6, 2),
        mode: ReminderMode.notification,
        exact: false,
        activeHours: false,
        windowStartMinute: 480,
        windowEndMinute: 1320,
        active: true,
      );

      expect(item.nextAt(DateTime(2026, 6, 2, 9)), DateTime(2026, 6, 2, 20));
      expect(item.nextAt(DateTime(2026, 6, 2, 20, 1)), isNull);
    });

    test('missing legacy end date round-trips without changing cadence', () {
      final legacy = Reminder(
        id: 'legacy',
        title: 'Legacy reminder',
        intervalMinutes: 60,
        startAt: DateTime(2026, 6, 1, 8),
        mode: ReminderMode.notification,
        exact: false,
        activeHours: false,
        windowStartMinute: 480,
        windowEndMinute: 1320,
        active: true,
      ).toJson()..remove('endDate');
      final restored = Reminder.fromJson(
        jsonDecode(jsonEncode(legacy)) as Map<String, dynamic>,
      );

      expect(restored.endDate, isNull);
      expect(
        restored.nextAt(DateTime(2026, 6, 1, 9)),
        DateTime(2026, 6, 1, 10),
      );
      expect(restored.toJson().containsKey('endDate'), isFalse);
    });

    test('date identifier stays local-calendar stable across DST', () {
      final end = DateTime(2026, 3, 8);
      final identifier = localDateIdentifier(end);
      final restored = parseLocalDateIdentifier(identifier)!;

      expect(identifier, '2026-03-08');
      expect(restored.isUtc, isFalse);
      expect(compareLocalDates(restored, end), 0);
      expect(parseLocalDateIdentifier('2026-02-30'), isNull);
    });

    test('anchored cadence remains eligible through a local DST date', () {
      final start = DateTime(2026, 3, 7, 20);
      final item = Reminder(
        id: 'dst-course',
        title: 'Local date course',
        intervalMinutes: 8 * 60,
        startAt: start,
        endDate: DateTime(2026, 3, 8),
        mode: ReminderMode.notification,
        exact: false,
        activeHours: false,
        windowStartMinute: 0,
        windowEndMinute: 1439,
        active: true,
      );
      final next = item.nextAt(start.add(const Duration(hours: 7)));

      expect(next, start.add(const Duration(hours: 8)));
      expect(localDateIdentifier(next!), '2026-03-08');
      expect(item.nextAt(DateTime(2026, 3, 8, 22)), isNull);
    });

    test('supports active hours that cross midnight', () {
      final item = Reminder(
        id: 'medicine',
        title: 'Medicine',
        intervalMinutes: 5 * 60,
        startAt: DateTime(2026, 1, 1, 21),
        mode: ReminderMode.alarm,
        exact: true,
        activeHours: true,
        windowStartMinute: 22 * 60,
        windowEndMinute: 6 * 60,
        active: true,
      );

      expect(item.nextAt(DateTime(2026, 1, 1, 22)), DateTime(2026, 1, 2, 2));
    });

    test(
      'returns no delivery when the anchored cadence never meets the window',
      () {
        final item = Reminder(
          id: 'narrow-window',
          title: 'Check in',
          intervalMinutes: 5,
          startAt: DateTime(2026, 1, 1, 8),
          mode: ReminderMode.notification,
          exact: false,
          activeHours: true,
          windowStartMinute: 8 * 60 + 1,
          windowEndMinute: 8 * 60 + 2,
          active: true,
        );

        expect(item.nextAt(DateTime(2026, 1, 1, 7)), isNull);
      },
    );
  });

  group('calendar recurrence', () {
    test(
      'monthly dates clamp to shorter months and retain the original day',
      () {
        final event = DateEvent(
          id: 'monthsary',
          title: 'Monthsary',
          dateAt: DateTime(2026, 1, 31),
          cycle: EventCycle.monthly,
          allDay: true,
          advanceMinutes: 0,
        );

        expect(event.nextAt(DateTime(2026, 2, 1)), DateTime(2026, 2, 28));
        expect(event.nextAt(DateTime(2026, 3, 1)), DateTime(2026, 3, 31));
      },
    );

    test(
      'Feb 29 birthdays use Feb 28 in non-leap years and recover the anchor',
      () {
        final event = DateEvent(
          id: 'birthday',
          title: 'Birthday',
          dateAt: DateTime(2024, 2, 29, 9),
          cycle: EventCycle.yearly,
          allDay: false,
          advanceMinutes: 0,
        );

        expect(event.nextAt(DateTime(2025, 1, 1)), DateTime(2025, 2, 28, 9));
        expect(event.nextAt(DateTime(2028, 1, 1)), DateTime(2028, 2, 29, 9));
      },
    );

    test('today has a human countdown for all-day and timed events', () {
      final today = DateTime(2026, 4, 5);
      final allDay = DateEvent(
        id: 'all',
        title: 'Today',
        dateAt: today,
        cycle: EventCycle.once,
        allDay: true,
        advanceMinutes: 0,
      );
      final timed = DateEvent(
        id: 'timed',
        title: 'Today',
        dateAt: DateTime(2026, 4, 5, 15, 45),
        cycle: EventCycle.once,
        allDay: false,
        advanceMinutes: 0,
      );

      expect(allDay.countdown(DateTime(2026, 4, 5, 11)), 'Today');
      expect(timed.countdown(DateTime(2026, 4, 5, 14)), '1h 45m today');
    });
  });
}
