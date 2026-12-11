import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remind_me/app.dart';
import 'package:remind_me/editors.dart';
import 'package:remind_me/models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('new reminder can choose an inclusive end date in Timing', (
    tester,
  ) async {
    var savedReminder;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () async {
                  savedReminder = await showModalBottomSheet<Reminder>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => const ReminderEditor(),
                  );
                },
                child: const Text('Create reminder'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Create reminder'));
    await tester.pumpAndSettle();
    expect(find.text('ENDS (OPTIONAL)'), findsOneWidget);
    await tester.ensureVisible(find.text('No end date'));
    await tester.tap(find.text('No end date'));
    await tester.pumpAndSettle();

    final selectedDay = tester
        .widget<CalendarDatePicker>(find.byType(CalendarDatePicker))
        .initialDate!
        .day;
    await tester.tap(find.text('$selectedDay').last);
    await tester.tap(find.text('SET END DATE'));
    await tester.pumpAndSettle();
    expect(find.text('The final calendar day is included.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'Course reminder');
    await tester.enterText(find.byType(TextFormField).at(1), '8');
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.textContaining('inclusive'), findsOneWidget);
    await tester.tap(find.text('Save reminder'));
    await tester.pumpAndSettle();

    expect(savedReminder, isA<Reminder>());
    final saved = savedReminder as Reminder;
    expect(saved.endDate, isNotNull);
    expect(compareLocalDates(saved.endDate!, saved.startAt), 0);
  });

  testWidgets('editing can remove an end date and save without one', (
    tester,
  ) async {
    final start = DateTime.now().add(const Duration(hours: 1));
    final initial = Reminder(
      id: 'course',
      title: 'Course reminder',
      intervalMinutes: 480,
      startAt: start,
      endDate: dateAtMidnight(start),
      mode: ReminderMode.notification,
      exact: false,
      activeHours: false,
      windowStartMinute: 480,
      windowEndMinute: 1320,
      active: true,
    );
    var savedReminder;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () async {
                  savedReminder = await showModalBottomSheet<Reminder>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => ReminderEditor(initial: initial),
                  );
                },
                child: const Text('Edit reminder'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Edit reminder'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Remove'));
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(find.text('No end date'), findsOneWidget);
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(savedReminder, isA<Reminder>());
    expect((savedReminder as Reminder).endDate, isNull);
  });

  testWidgets('moving the start later shows the end-date validation error', (
    tester,
  ) async {
    final start = DateTime.now().add(const Duration(days: 2));
    final initial = Reminder(
      id: 'course',
      title: 'Course reminder',
      intervalMinutes: 480,
      startAt: start,
      endDate: dateAtMidnight(start),
      mode: ReminderMode.notification,
      exact: false,
      activeHours: false,
      windowStartMinute: 480,
      windowEndMinute: 1320,
      active: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => ReminderEditor(initial: initial),
                ),
                child: const Text('Edit reminder'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Edit reminder'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(formatDate(start)).first);
    await tester.tap(find.text(formatDate(start)).first);
    await tester.pumpAndSettle();
    final nextDay = DateTime(start.year, start.month, start.day + 1).day;
    await tester.tap(find.text('$nextDay').last);
    await tester.tap(find.text('SET DATE'));
    await tester.pumpAndSettle();

    expect(
      find.text('End date must be the start date or later.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('finished reminders are clear on Today and remain editable', (
    tester,
  ) async {
    final endDate = DateTime(2026, 6, 1);
    final now = DateTime(2026, 6, 2, 9);
    final reminder = Reminder(
      id: 'finished',
      title: 'Finished course',
      intervalMinutes: 480,
      startAt: DateTime(2026, 6, 1, 8),
      endDate: endDate,
      mode: ReminderMode.notification,
      exact: false,
      activeHours: false,
      windowStartMinute: 480,
      windowEndMinute: 1320,
      active: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: TodayPage(
          reminders: [reminder],
          events: const [],
          exactUnavailable: const {},
          now: now,
          reduceMotion: false,
          onAddReminder: () {},
          onAddEvent: () {},
          onOpenReminders: () {},
          onOpenDates: () {},
          onReviewExact: () {},
        ),
      ),
    );
    expect(find.text('No alerts remaining'), findsOneWidget);
    expect(find.textContaining('Finished reminders stay'), findsOneWidget);

    var edited = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: ReminderListPage(
          reminders: [reminder],
          now: now,
          exactUnavailable: const {},
          onAdd: () {},
          onEdit: (_) => edited = true,
          onDelete: (_) {},
          onActiveChanged: (_, _) {},
        ),
      ),
    );
    expect(find.text('Ended ${formatDate(endDate)}'), findsOneWidget);
    await tester.tap(find.text('Finished course'));
    expect(edited, isTrue);
  });
}
