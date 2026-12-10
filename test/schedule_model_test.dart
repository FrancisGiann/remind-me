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
