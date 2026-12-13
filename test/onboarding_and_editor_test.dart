import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remind_me/app.dart';
import 'package:remind_me/editors.dart';
import 'package:remind_me/models.dart';

const _channel = MethodChannel('dev.giann.remind_me/native');

class _NativeState {
  bool setupComplete = false;
  bool notificationsAllowed = false;
  bool canAskAgain = true;
  bool needsSettings = false;
  bool requestGrant = true;
  bool completeSetupSucceeds = true;
  int notificationRequests = 0;
  int setupCompletions = 0;
  final List<String> calls = [];
  final List<String> channelSettings = [];
  final List<Map<String, dynamic>> reminders = [];
  final List<Map<String, dynamic>> dates = [];
  final Map<String, dynamic> notificationChannels = {
    'reminders': {
      'enabled': true,
      'headsUp': true,
      'sound': true,
      'vibration': true,
      'importance': 4,
    },
    'alarmAlerts': {
      'enabled': true,
      'headsUp': true,
      'sound': true,
      'vibration': true,
      'importance': 4,
    },
    'alarmControls': {
      'enabled': true,
      'headsUp': true,
      'sound': false,
      'vibration': false,
      'importance': 4,
    },
  };

  Future<Object?> handle(MethodCall call) async {
    calls.add(call.method);
    switch (call.method) {
      case 'loadSchedule':
        return jsonEncode({
          'version': 1,
          'reminders': reminders,
          'events': dates,
        });
      case 'permissions':
        return {
          'notifications': notificationsAllowed,
          'runtimeNotifications': notificationsAllowed,
          'notificationsPrompted': notificationRequests > 0,
          'notificationsCanAskAgain': canAskAgain,
          'notificationsNeedSettings': needsSettings,
          'exactAlarms': true,
          'notificationChannels': notificationChannels,
        };
      case 'activeAlarms':
        return <Map<String, String>>[];
      case 'setupComplete':
        return setupComplete;
      case 'completeSetup':
        setupCompletions += 1;
        if (!completeSetupSucceeds) return false;
        setupComplete = true;
        return true;
      case 'requestNotifications':
        notificationRequests += 1;
        notificationsAllowed = requestGrant;
        if (!requestGrant) {
          canAskAgain = false;
          needsSettings = true;
        }
        return {
          'notifications': notificationsAllowed,
          'notificationsCanAskAgain': canAskAgain,
          'notificationsNeedSettings': needsSettings,
          'exactAlarms': true,
        };
      case 'saveSchedule':
        return {
          'ok': true,
          'exactAllowed': true,
          'notificationsAllowed': notificationsAllowed,
          'exactDeniedIds': <String>[],
        };
      case 'openNotificationSettings':
        return true;
      case 'openNotificationChannelSettings':
        channelSettings.add(
          (call.arguments as Map<Object?, Object?>)['channel']! as String,
        );
        return true;
      case 'openExactAlarmSettings':
        return true;
      default:
        throw PlatformException(code: 'not_implemented');
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _NativeState native;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    native = _NativeState();
    messenger.setMockMethodCallHandler(_channel, native.handle);
  });

  tearDown(() => messenger.setMockMethodCallHandler(_channel, null));

  testWidgets('first launch asks only after the user taps enable', (
    tester,
  ) async {
    await tester.pumpWidget(const RemindMeApp());
    await tester.pumpAndSettle();

    expect(
      find.byType(WelcomeScreen),
      findsOneWidget,
      reason: 'Native calls: ${native.calls}',
    );
    expect(
      find.text('Enable notifications'),
      findsOneWidget,
      reason:
          'Native calls: ${native.calls}; visible text: ${tester.widgetList<Text>(find.byType(Text)).map((text) => text.data).toList()}; permission state: ${tester.widget<WelcomeScreen>(find.byType(WelcomeScreen)).notificationsAllowed}/${tester.widget<WelcomeScreen>(find.byType(WelcomeScreen)).canAskAgain}/${tester.widget<WelcomeScreen>(find.byType(WelcomeScreen)).needsSettings}',
    );
    expect(native.notificationRequests, 0);

    await tester.tap(find.text('Enable notifications'));
    await tester.pumpAndSettle();

    expect(native.notificationRequests, 1);
    expect(native.setupCompletions, 1);
    expect(find.text('Upcoming'), findsOneWidget);
  });

  testWidgets('legacy saved items survive a denied permission and skip', (
    tester,
  ) async {
    native.requestGrant = false;
    native.reminders.add(
      Reminder(
        id: 'stretch',
        title: 'Stretch break',
        intervalMinutes: 60,
        startAt: DateTime.now().add(const Duration(hours: 1)),
        mode: ReminderMode.notification,
        exact: false,
        activeHours: false,
        windowStartMinute: 480,
        windowEndMinute: 1320,
        active: true,
      ).toJson(),
    );
    native.dates.add(
      DateEvent(
        id: 'birthday',
        title: 'Birthday',
        dateAt: DateTime.now().add(const Duration(days: 40)),
        cycle: EventCycle.yearly,
        allDay: true,
        advanceMinutes: 0,
      ).toJson(),
    );

    await tester.pumpWidget(const RemindMeApp());
    await tester.pumpAndSettle();
    expect(
      find.text('This device has 1 reminder and 1 date. They will be kept.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Enable notifications'));
    await tester.pumpAndSettle();
    expect(native.notificationRequests, 1);
    expect(native.calls, isNot(contains('openNotificationSettings')));
    expect(find.text('Open notification settings'), findsOneWidget);
    expect(find.text('Continue without notifications'), findsOneWidget);

    await tester.tap(find.text('Continue without notifications'));
    await tester.pumpAndSettle();
    expect(native.setupComplete, isTrue);
    expect(find.text('Upcoming'), findsOneWidget);
    expect(find.text('Stretch break'), findsWidgets);
    expect(native.reminders.single['id'], 'stretch');
    expect(native.dates.single['id'], 'birthday');

    await tester.pumpWidget(const RemindMeApp());
    await tester.pumpAndSettle();
    expect(find.text('Make space for the things that matter.'), findsNothing);
    expect(find.text('Stretch break'), findsWidgets);
  });

  testWidgets('blocked permission opens Settings only on a separate tap', (
    tester,
  ) async {
    native.canAskAgain = false;
    native.needsSettings = true;

    await tester.pumpWidget(const RemindMeApp());
    await tester.pumpAndSettle();
    expect(native.calls, isNot(contains('openNotificationSettings')));

    await tester.tap(find.text('Open notification settings'));
    await tester.pumpAndSettle();
    expect(native.calls, contains('openNotificationSettings'));
    expect(native.setupComplete, isFalse);
  });

  testWidgets('setup persistence failure is shown and keeps onboarding open', (
    tester,
  ) async {
    native.canAskAgain = false;
    native.completeSetupSucceeds = false;

    await tester.pumpWidget(const RemindMeApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue without notifications'));
    await tester.pumpAndSettle();

    expect(
      find.text('Could not save setup. Please try again.'),
      findsOneWidget,
    );
    expect(find.byType(WelcomeScreen), findsOneWidget);
    expect(native.setupComplete, isFalse);
  });

  testWidgets('settings open each notification channel directly', (tester) async {
    native.setupComplete = true;
    native.notificationsAllowed = true;

    await tester.pumpWidget(const RemindMeApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Reminder alerts'), findsOneWidget);
    expect(find.text('Alarm fallback alerts'), findsOneWidget);
    expect(find.text('Ringing controls'), findsOneWidget);
    await tester.tap(find.text('Alarm fallback alerts'));
    await tester.pumpAndSettle();
    expect(native.channelSettings, ['alarmAlerts']);
  });

  testWidgets('new reminders disclose advanced options in a guided flow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var savedReminder;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(1.4),
              size: const Size(320, 760),
            ),
            child: Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () async {
                    savedReminder = await showModalBottomSheet<Reminder>(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => const ReminderEditor(),
                    );
                  },
                  child: const Text('Create'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('NEW REMINDER · STEP 1 OF 2'), findsOneWidget);
    expect(find.text('Exact timing'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.enterText(find.byType(TextFormField).at(0), 'Stretch break');
    await tester.enterText(find.byType(TextFormField).at(1), '8');
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('NEW REMINDER · STEP 2 OF 2'), findsOneWidget);
    expect(
      find.textContaining('Stretch break · every 8 hours'),
      findsOneWidget,
    );
    expect(find.text('Exact timing'), findsNothing);

    await tester.ensureVisible(find.text('More options'));
    await tester.tap(find.text('More options'));
    await tester.pumpAndSettle();
    expect(find.text('Exact timing'), findsOneWidget);
    expect(find.text('Active hours only'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text('NEW REMINDER · STEP 1 OF 2'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Stretch break · every 8 hours'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Save reminder'));
    await tester.pumpAndSettle();
    expect(savedReminder, isA<Reminder>());
    expect((savedReminder as Reminder).intervalMinutes, 480);
    expect(tester.takeException(), isNull);
  });

  testWidgets('choosing Alarm recommends exact timing and offers its settings', (
    tester,
  ) async {
    Reminder? savedReminder;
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
                    builder: (_) => const ReminderEditor(exactAllowed: false),
                  );
                },
                child: const Text('Create'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Medication');
    await tester.enterText(find.byType(TextFormField).at(1), '8');
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Alarm'));
    await tester.pumpAndSettle();
    expect(find.text('Exact timing · All day'), findsOneWidget);
    expect(find.text('Enable exact alarm access'), findsOneWidget);
    await tester.tap(find.text('Enable exact alarm access'));
    await tester.pumpAndSettle();
    expect(native.calls, contains('openExactAlarmSettings'));

    await tester.tap(find.text('Save reminder'));
    await tester.pumpAndSettle();
    expect(savedReminder, isNotNull);
    expect(savedReminder!.mode, ReminderMode.alarm);
    expect(savedReminder!.exact, isTrue);
  });

  testWidgets('an explicit approximate Alarm choice is retained', (
    tester,
  ) async {
    Reminder? savedReminder;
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
                child: const Text('Create'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Water break');
    await tester.enterText(find.byType(TextFormField).at(1), '8');
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alarm'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('More options'));
    await tester.tap(find.text('More options'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(Switch).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Approximate timing uses a single audible alert'), findsOneWidget);

    await tester.tap(find.text('Save reminder'));
    await tester.pumpAndSettle();
    expect(savedReminder!.mode, ReminderMode.alarm);
    expect(savedReminder!.exact, isFalse);
  });

  testWidgets('event editor reflows time and advance controls at large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(1.4),
              size: const Size(320, 900),
            ),
            child: Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => const EventEditor(),
                  ),
                  child: const Text('Create date'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Create date'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch).at(0));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch).at(1));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(SegmentedButton<String>));
    await tester.pumpAndSettle();

    expect(find.byType(SegmentedButton<String>), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
