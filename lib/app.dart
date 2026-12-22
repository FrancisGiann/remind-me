import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import 'editors.dart';
import 'models.dart';
import 'native_bridge.dart';

const ink = Color(0xFF17231E);
const inkSoft = Color(0xFF283A31);
const leaf = Color(0xFFB6D681);
const lime = Color(0xFFD8F56C);
const paper = Color(0xFFF4F3EE);
const card = Color(0xFFFFFEFA);
const muted = Color(0xFF68736A);
const line = Color(0xFFE5E7DE);
const clay = Color(0xFFD3A58A);

ThemeData buildTheme() {
  final scheme = const ColorScheme.light(
    primary: ink,
    onPrimary: Colors.white,
    secondary: leaf,
    onSecondary: ink,
    surface: card,
    onSurface: ink,
    error: Color(0xFFB94D3C),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: paper,
    fontFamily: 'sans-serif',
    textTheme: const TextTheme(
      displayLarge: TextStyle(
        fontSize: 40,
        height: 1.0,
        fontWeight: FontWeight.w600,
        letterSpacing: -1.8,
        color: ink,
      ),
      displayMedium: TextStyle(
        fontSize: 32,
        height: 1.05,
        fontWeight: FontWeight.w600,
        letterSpacing: -1.1,
        color: ink,
      ),
      headlineSmall: TextStyle(
        fontSize: 22,
        height: 1.12,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.45,
        color: ink,
      ),
      titleLarge: TextStyle(
        fontSize: 18,
        height: 1.18,
        fontWeight: FontWeight.w600,
        color: ink,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        height: 1.25,
        fontWeight: FontWeight.w600,
        color: ink,
      ),
      bodyLarge: TextStyle(fontSize: 16, height: 1.45, color: ink),
      bodyMedium: TextStyle(fontSize: 14, height: 1.45, color: ink),
      bodySmall: TextStyle(fontSize: 13, height: 1.4, color: muted),
      labelLarge: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFFF1F2EB),
      hintStyle: const TextStyle(color: Color(0xFF68736A), fontSize: 16),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: ink, width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFFB94D3C)),
      ),
    ),
    cardTheme: CardThemeData(
      color: card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.transparent,
      modalBackgroundColor: Colors.transparent,
      showDragHandle: false,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: ink,
      contentTextStyle: const TextStyle(color: Colors.white, fontSize: 13),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      indicatorColor: const Color(0xFFE8EEDD),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          color: states.contains(WidgetState.selected) ? ink : muted,
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w600
              : FontWeight.w500,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: ink,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: ink,
        minimumSize: const Size(0, 52),
        side: const BorderSide(color: line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? ink
            : const Color(0xFFFAFAF5),
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? leaf
            : const Color(0xFFE1E4DC),
      ),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      headerBackgroundColor: ink,
      headerForegroundColor: Colors.white,
      dayForegroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? Colors.white : ink,
      ),
      dayBackgroundColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? ink : Colors.transparent,
      ),
      todayForegroundColor: WidgetStateProperty.all(ink),
      todayBorder: const BorderSide(color: leaf, width: 1.5),
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      hourMinuteShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      dialBackgroundColor: const Color(0xFFF0F1E9),
      dialHandColor: ink,
      hourMinuteColor: const Color(0xFFF0F1E9),
      hourMinuteTextColor: ink,
      dayPeriodColor: const Color(0xFFE8EEDD),
      dayPeriodTextColor: ink,
    ),
  );
}

class RemindMeApp extends StatelessWidget {
  const RemindMeApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Remind Me',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    home: const RemindMeHome(),
  );
}

enum _Section { today, reminders, dates }

enum _ExactChoice { approximate, paused, settings }

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({
    super.key,
    required this.notificationsAllowed,
    required this.canAskAgain,
    required this.needsSettings,
    required this.savedReminderCount,
    required this.savedDateCount,
    required this.reduceMotion,
    required this.onEnableNotifications,
    required this.onOpenSettings,
    required this.onContinue,
  });

  final bool notificationsAllowed;
  final bool canAskAgain;
  final bool needsSettings;
  final int savedReminderCount;
  final int savedDateCount;
  final bool reduceMotion;
  final Future<void> Function() onEnableNotifications;
  final Future<void> Function() onOpenSettings;
  final Future<void> Function() onContinue;

  @override
  Widget build(BuildContext context) {
    final hasSavedData = savedReminderCount + savedDateCount > 0;
    final actionLabel = notificationsAllowed
        ? 'Continue to Remind Me'
        : needsSettings
        ? 'Open notification settings'
        : canAskAgain
        ? 'Enable notifications'
        : 'Continue without notifications';
    final action = notificationsAllowed || (!canAskAgain && !needsSettings)
        ? onContinue
        : needsSettings
        ? onOpenSettings
        : onEnableNotifications;

    return Scaffold(
      backgroundColor: paper,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 520,
                maxHeight: constraints.maxHeight,
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 10),
                    child: Row(
                      children: [
                        const BrandMark(size: 42),
                        const SizedBox(width: 12),
                        Text(
                          'REMIND ME',
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(
                                letterSpacing: 1.4,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(24, 10, 24, 20),
                      child: Column(
                        children: [
                          SizedBox(
                            height: constraints.maxHeight > 700 ? 24 : 8,
                          ),
                          Center(
                            child: Semantics(
                              image: true,
                              label: 'Notification bell and leaf',
                              child: ExcludeSemantics(
                                child: Container(
                                  width: 104,
                                  height: 104,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE7EBDD),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: const Color(0xFFD8DECF),
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: const BrandMark(size: 72),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 25),
                          Text(
                            hasSavedData
                                ? 'Your reminders are still here.'
                                : 'Make space for the things that matter.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.displayMedium
                                ?.copyWith(fontSize: 31, height: 1.08),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            hasSavedData
                                ? 'Your reminders and dates stay on this device. Choose whether Remind Me can send alerts.'
                                : 'Get a notification when a reminder or date is due. Remind Me only asks after you choose.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyLarge
                                ?.copyWith(color: muted, height: 1.45),
                          ),
                          if (hasSavedData) ...[
                            const SizedBox(height: 20),
                            _SavedDataNote(
                              reminderCount: savedReminderCount,
                              dateCount: savedDateCount,
                            ),
                          ],
                          const SizedBox(height: 22),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: card,
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(color: line),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  notificationsAllowed
                                      ? Icons.notifications_active_rounded
                                      : Icons.notifications_none_rounded,
                                  color: inkSoft,
                                  size: 25,
                                ),
                                const SizedBox(width: 13),
                                Expanded(
                                  child: AnimatedSwitcher(
                                    duration: reduceMotion
                                        ? Duration.zero
                                        : const Duration(milliseconds: 180),
                                    child: Column(
                                      key: ValueKey(
                                        '$notificationsAllowed:$canAskAgain:$needsSettings',
                                      ),
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          notificationsAllowed
                                              ? 'Notifications are on'
                                              : needsSettings
                                              ? 'Allow notifications in Settings'
                                              : canAskAgain
                                              ? 'Get alerts when it matters'
                                              : 'Notifications are off',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium,
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          notificationsAllowed
                                              ? 'You can change this later in Android settings.'
                                              : needsSettings
                                              ? 'Android has turned off the permission prompt. Open settings to allow alerts.'
                                              : canAskAgain
                                              ? 'Android will ask before Remind Me can show an alert.'
                                              : 'You can still use the app and allow notifications later in settings.',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(color: muted),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 10, 24, 18),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: action,
                            icon: Icon(
                              notificationsAllowed
                                  ? Icons.arrow_forward_rounded
                                  : needsSettings
                                  ? Icons.settings_rounded
                                  : canAskAgain
                                  ? Icons.notifications_active_rounded
                                  : Icons.arrow_forward_rounded,
                            ),
                            label: Text(actionLabel),
                          ),
                        ),
                        if (!notificationsAllowed &&
                            (canAskAgain || needsSettings)) ...[
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton(
                              onPressed: onContinue,
                              child: const Text(
                                'Continue without notifications',
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Text(
                          'You can change notification access any time in Settings.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SavedDataNote extends StatelessWidget {
  const _SavedDataNote({required this.reminderCount, required this.dateCount});

  final int reminderCount;
  final int dateCount;

  @override
  Widget build(BuildContext context) {
    final reminders =
        '$reminderCount ${reminderCount == 1 ? 'reminder' : 'reminders'}';
    final dates = '$dateCount ${dateCount == 1 ? 'date' : 'dates'}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      decoration: BoxDecoration(
        color: const Color(0xFFE9EFDF),
        borderRadius: BorderRadius.circular(17),
      ),
      child: Row(
        children: [
          const Icon(Icons.lock_outline_rounded, color: inkSoft, size: 21),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              'This device has $reminders and $dates. They will be kept.',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: inkSoft, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 42});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: ink,
      borderRadius: BorderRadius.circular(size * .34),
    ),
    child: Stack(
      alignment: Alignment.center,
      children: [
        Icon(Icons.notifications_active_rounded, color: lime, size: size * .58),
        Positioned(
          right: size * .18,
          top: size * .17,
          child: Container(
            width: size * .11,
            height: size * .11,
            decoration: const BoxDecoration(
              color: clay,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ],
    ),
  );
}

class RemindMeHome extends StatefulWidget {
  const RemindMeHome({super.key});

  @override
  State<RemindMeHome> createState() => _RemindMeHomeState();
}

class _RemindMeHomeState extends State<RemindMeHome>
    with WidgetsBindingObserver {
  _Section _section = _Section.today;
  List<Reminder> _reminders = const [];
  List<DateEvent> _events = const [];
  List<Map<String, String>> _ringing = const [];
  bool _loading = true;
  bool _setupComplete = false;
  bool _notificationsAllowed = true;
  bool _notificationsCanAskAgain = false;
  bool _notificationsNeedSettings = false;
  Map<String, dynamic> _notificationChannels = const {};
  bool _exactAllowed = true;
  bool _showingExactSheet = false;
  bool _reduceMotion = false;
  Set<String> _exactUnavailable = {};
  String? _promptedIds;
  Timer? _clock;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load(checkExact: true);
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock?.cancel();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.of(context).disableAnimations;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _load(checkExact: true);
    }
  }

  Future<void> _load({bool checkExact = false}) async {
    final loaded = await Future.wait<Object>([
      NativeBridge.loadSchedule(),
      NativeBridge.permissions(),
      NativeBridge.activeAlarms(),
      NativeBridge.setupComplete(),
    ]);
    try {
      final decoded = jsonDecode(loaded[0] as String) as Map<String, dynamic>;
      final permissions = loaded[1] as Map<String, dynamic>;
      final notificationChannels = Map<String, dynamic>.from(
        permissions['notificationChannels'] as Map? ?? const {},
      );
      final reminders = (decoded['reminders'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(Reminder.fromJson)
          .toList();
      final events = (decoded['events'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(DateEvent.fromJson)
          .toList();
      final activeAlarms = (loaded[2] as List<Map<String, String>>);
      final setupComplete = loaded[3] as bool;
      final loadedAt = DateTime.now();
      final denied = reminders
          .where(
            (reminder) =>
                reminder.active &&
                reminder.exact &&
                permissions['exactAlarms'] != true &&
                reminder.nextAt(loadedAt) != null,
          )
          .map((reminder) => reminder.id)
          .toSet();
      if (!mounted) return;
      setState(() {
        _reminders = reminders;
        _events = events;
        _ringing = activeAlarms;
        _setupComplete = setupComplete;
        _notificationsAllowed = permissions['notifications'] == true;
        _notificationsCanAskAgain =
            permissions['notificationsCanAskAgain'] == true;
        _notificationsNeedSettings =
            permissions['notificationsNeedSettings'] == true;
        _notificationChannels = notificationChannels;
        _exactAllowed = permissions['exactAlarms'] == true;
        _exactUnavailable = denied;
        _loading = false;
        _now = loadedAt;
      });
      if (checkExact && setupComplete && denied.isNotEmpty) {
        _maybeShowExactChoice(denied);
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<Map<String, dynamic>> _save() async {
    final result = await NativeBridge.saveSchedule({
      'version': 1,
      'reminders': _reminders
          .map((item) => item.toJson())
          .toList(growable: false),
      'events': _events.map((item) => item.toJson()).toList(growable: false),
    });
    if (result['ok'] == false && mounted) {
      _snack(result['error']?.toString() ?? 'Could not save your changes.');
    }
    final denied = (result['exactDeniedIds'] as List<dynamic>? ?? const [])
        .map((value) => value.toString())
        .where((id) => !id.startsWith('event:'))
        .toSet();
    if (mounted && result['ok'] == true) {
      setState(() {
        _exactAllowed = result['exactAllowed'] == true;
        _notificationsAllowed = result['notificationsAllowed'] == true;
        _notificationChannels = Map<String, dynamic>.from(
          result['notificationChannels'] as Map? ?? _notificationChannels,
        );
        _exactUnavailable = denied;
      });
    }
    if (denied.isNotEmpty && mounted) {
      await _maybeShowExactChoice(denied);
    }
    return result;
  }

  Future<void> _completeSetup() async {
    final saved = await NativeBridge.completeSetup();
    if (!mounted) return;
    if (!saved) {
      _snack('Could not save setup. Please try again.');
      return;
    }
    setState(() => _setupComplete = true);
    await _load(checkExact: true);
  }

  Future<void> _requestNotificationsFromSetup() async {
    final state = await NativeBridge.requestNotifications();
    if (!mounted) return;
    setState(() {
      _notificationsAllowed = state['notifications'] == true;
      _notificationsCanAskAgain = state['notificationsCanAskAgain'] == true;
      _notificationsNeedSettings = state['notificationsNeedSettings'] == true;
    });
    if (_notificationsAllowed) await _completeSetup();
  }

  Future<void> _recoverNotifications() async {
    if (_notificationsCanAskAgain) {
      final state = await NativeBridge.requestNotifications();
      if (!mounted) return;
      setState(() {
        _notificationsAllowed = state['notifications'] == true;
        _notificationsCanAskAgain = state['notificationsCanAskAgain'] == true;
        _notificationsNeedSettings = state['notificationsNeedSettings'] == true;
      });
      if (_notificationsAllowed) {
        _snack('Notifications are on.');
      }
      return;
    }
    await NativeBridge.openNotificationSettings();
  }

  Future<void> _maybeShowExactChoice(
    Set<String> ids, {
    bool force = false,
  }) async {
    if (_showingExactSheet || ids.isEmpty) return;
    final key = ids.toList()..sort();
    final joined = key.join('|');
    if (!force && _promptedIds == joined) return;
    _showingExactSheet = true;
    _promptedIds = joined;
    final choice = await showModalBottomSheet<_ExactChoice>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      barrierColor: const Color(0x990F1913),
      builder: (context) => ChoiceSheet(
        icon: Icons.schedule_rounded,
        eyebrow: 'TIMING NEEDS A CHOICE',
        title: 'Exact access is off',
        message: 'These reminders are saved, but Android is not scheduling them. Choose approximate timing or leave them paused until exact access is available.',
        primaryLabel: 'Use approximate timing',
        primaryIcon: Icons.timelapse_rounded,
        onPrimary: () => Navigator.pop(context, _ExactChoice.approximate),
        secondaryLabel: 'Leave paused',
        onSecondary: () => Navigator.pop(context, _ExactChoice.paused),
        tertiaryLabel: 'Open exact alarm settings',
        onTertiary: () => Navigator.pop(context, _ExactChoice.settings),
      ),
    );
    _showingExactSheet = false;
    if (!mounted || choice == null) return;
    if (choice == _ExactChoice.settings) {
      _promptedIds = null;
      await NativeBridge.openExactAlarmSettings();
      return;
    }
    setState(() {
      _reminders = _reminders
          .map((reminder) {
            if (!ids.contains(reminder.id)) return reminder;
            return choice == _ExactChoice.approximate
                ? reminder.copyWith(exact: false)
                : reminder.copyWith(active: false);
          })
          .toList(growable: false);
      _exactUnavailable = {};
      _promptedIds = null;
    });
    await _save();
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _addOrEditReminder([Reminder? initial]) async {
    final result = await showModalBottomSheet<Reminder>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      barrierColor: const Color(0x990F1913),
      builder: (context) => ReminderEditor(
        initial: initial,
        exactAllowed: _exactAllowed,
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      final index = _reminders.indexWhere((item) => item.id == result.id);
      if (index < 0) {
        _reminders = [..._reminders, result];
      } else {
        final updated = [..._reminders];
        updated[index] = result;
        _reminders = updated;
      }
    });
    await _save();
  }

  Future<void> _addOrEditEvent([DateEvent? initial]) async {
    final result = await showModalBottomSheet<DateEvent>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      barrierColor: const Color(0x990F1913),
      builder: (context) => EventEditor(initial: initial),
    );
    if (result == null || !mounted) return;
    setState(() {
      final index = _events.indexWhere((item) => item.id == result.id);
      if (index < 0) {
        _events = [..._events, result];
      } else {
        final updated = [..._events];
        updated[index] = result;
        _events = updated;
      }
    });
    await _save();
  }

  Future<void> _deleteReminder(Reminder item) async {
    final remove = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      barrierColor: const Color(0x990F1913),
      builder: (context) => ConfirmSheet(
        title: 'Remove reminder?',
        message:
            '“${item.title}” and its next scheduled alert will be removed.',
        confirmLabel: 'Remove reminder',
      ),
    );
    if (remove != true || !mounted) return;
    setState(
      () => _reminders = _reminders
          .where((value) => value.id != item.id)
          .toList(growable: false),
    );
    await _save();
  }

  Future<void> _deleteEvent(DateEvent item) async {
    final remove = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      barrierColor: const Color(0x990F1913),
      builder: (context) => ConfirmSheet(
        title: 'Remove date?',
        message: '“${item.title}” will be removed from your calendar.',
        confirmLabel: 'Remove date',
      ),
    );
    if (remove != true || !mounted) return;
    setState(
      () => _events = _events
          .where((value) => value.id != item.id)
          .toList(growable: false),
    );
    await _save();
  }

  Future<void> _setReminderActive(Reminder reminder, bool active) async {
    setState(
      () => _reminders = _reminders
          .map(
            (item) =>
                item.id == reminder.id ? item.copyWith(active: active) : item,
          )
          .toList(growable: false),
    );
    await _save();
  }

  Future<void> _openSettings() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      barrierColor: const Color(0x990F1913),
      builder: (context) => SettingsSheet(
        notificationsAllowed: _notificationsAllowed,
        exactAllowed: _exactAllowed,
        notificationChannels: _notificationChannels,
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'notifications') {
      await NativeBridge.openNotificationSettings();
    } else if (action.startsWith('channel:')) {
      await NativeBridge.openNotificationChannelSettings(
        action.substring('channel:'.length),
      );
    } else if (action == 'alarm-settings') {
      await NativeBridge.openAlarmSettings();
    } else if (action == 'exact') {
      _promptedIds = null;
      await NativeBridge.openExactAlarmSettings();
    } else if (action == 'exact-choice') {
      await _maybeShowExactChoice(_exactUnavailable, force: true);
    }
  }

  Future<void> _showRingingControls() async {
    if (_ringing.isEmpty) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      barrierColor: const Color(0x990F1913),
      builder: (context) => RingingSheet(
        alarms: List.unmodifiable(_ringing),
        onDismiss: (id) async {
          await NativeBridge.stopAlarm(id);
          await _load();
        },
        onSnooze: (id) async {
          final snoozed = await NativeBridge.snoozeAlarm(id);
          await _load();
          return snoozed;
        },
      ),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: paper,
        body: Center(child: CircularProgressIndicator(color: ink)),
      );
    }
    if (!_setupComplete) {
      return WelcomeScreen(
        notificationsAllowed: _notificationsAllowed,
        canAskAgain: _notificationsCanAskAgain,
        needsSettings: _notificationsNeedSettings,
        savedReminderCount: _reminders.length,
        savedDateCount: _events.length,
        reduceMotion: _reduceMotion,
        onEnableNotifications: _requestNotificationsFromSetup,
        onOpenSettings: NativeBridge.openNotificationSettings,
        onContinue: _completeSetup,
      );
    }
    return Scaffold(
      backgroundColor: paper,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppHeader(onSettings: _openSettings, now: _now),
            if (!_notificationsAllowed)
              NotificationBanner(onTap: _recoverNotifications),
            if (_exactUnavailable.isNotEmpty)
              ExactBanner(
                count: _exactUnavailable.length,
                onTap: () =>
                    _maybeShowExactChoice(_exactUnavailable, force: true),
              ),
            if (_ringing.isNotEmpty)
              RingingBanner(
                count: _ringing.length,
                onTap: _showRingingControls,
              ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator(color: ink))
                  : AnimatedSwitcher(
                      duration: _reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 280),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      child: switch (_section) {
                        _Section.today => TodayPage(
                          key: const ValueKey('today'),
                          reminders: _reminders,
                          events: _events,
                          exactUnavailable: _exactUnavailable,
                          now: _now,
                          reduceMotion: _reduceMotion,
                          onAddReminder: () => _addOrEditReminder(),
                          onAddEvent: () => _addOrEditEvent(),
                          onOpenReminders: () =>
                              setState(() => _section = _Section.reminders),
                          onOpenDates: () =>
                              setState(() => _section = _Section.dates),
                          onReviewExact: () => _maybeShowExactChoice(
                            _exactUnavailable,
                            force: true,
                          ),
                        ),
                        _Section.reminders => ReminderListPage(
                          key: const ValueKey('reminders'),
                          reminders: _reminders,
                          now: _now,
                          exactUnavailable: _exactUnavailable,
                          onAdd: () => _addOrEditReminder(),
                          onEdit: _addOrEditReminder,
                          onDelete: _deleteReminder,
                          onActiveChanged: _setReminderActive,
                        ),
                        _Section.dates => EventListPage(
                          key: const ValueKey('dates'),
                          events: _events,
                          now: _now,
                          onAdd: () => _addOrEditEvent(),
                          onEdit: _addOrEditEvent,
                          onDelete: _deleteEvent,
                        ),
                      },
                    ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        height: 70,
        selectedIndex: _section.index,
        onDestinationSelected: (index) =>
            setState(() => _section = _Section.values[index]),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.wb_sunny_outlined),
            selectedIcon: Icon(Icons.wb_sunny_rounded),
            label: 'Today',
          ),
          NavigationDestination(
            icon: Icon(Icons.loop_rounded),
            selectedIcon: Icon(Icons.loop_rounded),
            label: 'Reminders',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_outlined),
            selectedIcon: Icon(Icons.event_rounded),
            label: 'Dates',
          ),
        ],
      ),
    );
  }
}

class AppHeader extends StatelessWidget {
  const AppHeader({super.key, required this.onSettings, required this.now});
  final VoidCallback onSettings;
  final DateTime now;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(22, 13, 16, 14),
    child: Row(
      children: [
        const BrandMark(size: 42),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'REMIND ME',
                style: Theme.of(context).textTheme.labelLarge
                    ?.copyWith(fontSize: 13, letterSpacing: 1.2),
              ),
              const SizedBox(height: 2),
              Text(
                formatDate(now),
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: muted),
              ),
            ],
          ),
        ),
        Semantics(
          button: true,
          label: 'Open settings',
          child: IconButton.filledTonal(
            onPressed: onSettings,
            icon: const Icon(Icons.tune_rounded),
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xFFE7EAE2),
              foregroundColor: ink,
            ),
            tooltip: 'Settings',
          ),
        ),
      ],
    ),
  );
}

class NotificationBanner extends StatelessWidget {
  const NotificationBanner({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xFFF5E9D9),
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Row(
          children: [
            const Icon(
              Icons.notifications_off_outlined,
              color: Color(0xFF754B2C),
              size: 19,
            ),
            const SizedBox(width: 9),
            const Expanded(
              child: Text(
                'Notifications are off for this app.',
                style: TextStyle(
                  color: Color(0xFF63462E),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Text(
              'Fix',
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(color: const Color(0xFF63462E)),
            ),
          ],
        ),
      ),
    ),
  );
}

class ExactBanner extends StatelessWidget {
  const ExactBanner({super.key, required this.count, required this.onTap});
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xFFFFF0DD),
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Row(
          children: [
            const Icon(
              Icons.schedule_rounded,
              color: Color(0xFF80532B),
              size: 19,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                '$count ${count == 1 ? 'reminder needs' : 'reminders need'} exact alarm access.',
                style: const TextStyle(
                  color: Color(0xFF63462E),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Text(
              'Review',
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(color: const Color(0xFF63462E)),
            ),
          ],
        ),
      ),
    ),
  );
}

class RingingBanner extends StatelessWidget {
  const RingingBanner({super.key, required this.count, required this.onTap});
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: ink,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
        child: Row(
          children: [
            const Icon(Icons.alarm_on_rounded, color: lime, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                count == 1
                    ? 'An alarm is ringing'
                    : '$count alarms are ringing',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const Text(
              'Control',
              style: TextStyle(
                color: lime,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right_rounded, color: lime, size: 18),
          ],
        ),
      ),
    ),
  );
}

class TodayPage extends StatelessWidget {
  const TodayPage({
    super.key,
    required this.reminders,
    required this.events,
    required this.exactUnavailable,
    required this.now,
    required this.reduceMotion,
    required this.onAddReminder,
    required this.onAddEvent,
    required this.onOpenReminders,
    required this.onOpenDates,
    required this.onReviewExact,
  });
  final List<Reminder> reminders;
  final List<DateEvent> events;
  final Set<String> exactUnavailable;
  final DateTime now;
  final bool reduceMotion;
  final VoidCallback onAddReminder;
  final VoidCallback onAddEvent;
  final VoidCallback onOpenReminders;
  final VoidCallback onOpenDates;
  final VoidCallback onReviewExact;

  @override
  Widget build(BuildContext context) {
    final reminderCandidates = reminders
        .where((item) => item.active && !exactUnavailable.contains(item.id))
        .map((item) => MapEntry(item, item.nextAt(now)))
        .toList();
    final active =
        reminderCandidates.where((entry) => entry.value != null).toList()
          ..sort((a, b) => a.value!.compareTo(b.value!));
    final noOccurrenceFits = reminderCandidates.any(
      (entry) => entry.value == null && entry.key.endDate == null,
    );
    final noAlertsRemain = reminderCandidates.any(
      (entry) => entry.value == null && entry.key.endDate != null,
    );
    final future = events.where((item) => item.nextAt(now) != null).toList()
      ..sort((a, b) => a.nextAt(now)!.compareTo(b.nextAt(now)!));
    final nextReminder = active.isEmpty ? null : active.first.key;
    final nextEvent = future.isEmpty ? null : future.first;

    return SingleChildScrollView(
      key: const PageStorageKey('today-scroll'),
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Upcoming',
                  style: Theme.of(context).textTheme.displayMedium
                      ?.copyWith(fontSize: 34),
                ),
              ),
              SizedBox(
                width: 73,
                height: 73,
                child: CustomPaint(
                  painter: OrbitPainter(reduceMotion: reduceMotion),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (nextReminder == null &&
              reminders.any(
                (item) => item.active && exactUnavailable.contains(item.id),
              ))
            ExactNeededCard(onTap: onReviewExact)
          else if (nextReminder == null && noOccurrenceFits)
            NoCadenceCard(onTap: onOpenReminders)
          else if (nextReminder == null && noAlertsRemain)
            EmptyNextCard(
              icon: Icons.event_busy_outlined,
              title: 'No alerts remaining',
              description: 'Finished reminders stay in your list so you can edit their end date.',
              buttonLabel: 'Review reminders',
              onTap: onOpenReminders,
            )
          else if (nextReminder == null)
            EmptyNextCard(
              icon: Icons.loop_rounded,
              title: 'No next reminder',
              description: 'Add a custom interval to get started.',
              buttonLabel: 'Create reminder',
              onTap: onAddReminder,
            )
          else
            NextReminderCard(reminder: nextReminder, now: now),
          const SizedBox(height: 14),
          if (nextEvent == null)
            NextEventEmptyCard(onTap: onAddEvent)
          else
            NextEventCard(event: nextEvent, now: now),
          const SizedBox(height: 28),
          SectionHeading(
            title: 'Your rhythm',
            trailing: 'See all',
            onTrailing: onOpenReminders,
          ),
          const SizedBox(height: 10),
          if (reminders.isEmpty)
            AddRow(label: 'Add a reminder', onTap: onAddReminder)
          else
            ...reminders
                .take(3)
                .map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: CompactReminderRow(
                      item: item,
                      now: now,
                      exactUnavailable: exactUnavailable.contains(item.id),
                    ),
                  ),
                ),
          const SizedBox(height: 21),
          SectionHeading(
            title: 'Dates to keep',
            trailing: 'See all',
            onTrailing: onOpenDates,
          ),
          const SizedBox(height: 10),
          if (events.isEmpty)
            AddRow(label: 'Add a date', onTap: onAddEvent)
          else
            ...future
                .take(2)
                .map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: CompactEventRow(item: item, now: now),
                  ),
                ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }
}

class OrbitPainter extends CustomPainter {
  const OrbitPainter({required this.reduceMotion});
  final bool reduceMotion;
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * .39;
    final ring = Paint()
      ..color = const Color(0xFFDADFD4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawCircle(center, radius, ring);
    canvas.drawCircle(
      center,
      radius * .59,
      ring..color = const Color(0xFFE3E6DD),
    );
    canvas.drawCircle(center, size.width * .12, Paint()..color = ink);
    final first = Paint()..color = leaf;
    final second = Paint()..color = clay;
    canvas.drawCircle(
      Offset(center.dx + radius * .68, center.dy - radius * .72),
      5,
      first,
    );
    canvas.drawCircle(
      Offset(center.dx - radius * .8, center.dy + radius * .35),
      3.5,
      second,
    );
  }

  @override
  bool shouldRepaint(covariant OrbitPainter oldDelegate) =>
      oldDelegate.reduceMotion != reduceMotion;
}

class NextReminderCard extends StatelessWidget {
  const NextReminderCard({
    super.key,
    required this.reminder,
    required this.now,
  });
  final Reminder reminder;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final next = reminder.nextAt(now);
    final countdown = next == null ? 'Paused' : _countdownTo(next, now);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(21, 19, 18, 18),
      decoration: BoxDecoration(
        color: ink,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -38,
            top: -45,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: .08),
                  width: 24,
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: lime,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'NEXT REMINDER',
                    style: TextStyle(
                      color: Color(0xFFBCCDBE),
                      fontSize: 12,
                      letterSpacing: 1.3,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    reminder.mode == ReminderMode.alarm
                        ? Icons.alarm_rounded
                        : Icons.notifications_none_rounded,
                    color: const Color(0xFFBCCDBE),
                    size: 18,
                  ),
                ],
              ),
              const SizedBox(height: 15),
              Text(
                reminder.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 23,
                  height: 1.08,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -.5,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${reminder.intervalLabel}  ·  ${reminder.activeHours ? 'Active hours' : 'Any time'}${reminder.endDate == null ? '' : '  ·  Ends ${formatDate(reminder.endDate!)}'}',
                style: const TextStyle(color: Color(0xFFBDCCBD), fontSize: 12),
              ),
              const SizedBox(height: 17),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Text(
                      countdown,
                      style: const TextStyle(
                        color: lime,
                        fontSize: 25,
                        height: 1,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -.5,
                      ),
                    ),
                  ),
                  if (next != null)
                    Text(
                      'at ${formatClock(next)}',
                      style: const TextStyle(
                        color: Color(0xFFC9D3C9),
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class EmptyNextCard extends StatelessWidget {
  const EmptyNextCard({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.buttonLabel,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String description;
  final String buttonLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: ink,
      borderRadius: BorderRadius.circular(25),
    ),
    child: Row(
      children: [
        Container(
          width: 47,
          height: 47,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .1),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(icon, color: lime),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: const TextStyle(color: Color(0xFFBDCCBD), fontSize: 12),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: onTap,
          tooltip: buttonLabel,
          icon: const Icon(Icons.add_circle_rounded, color: lime, size: 30),
        ),
      ],
    ),
  );
}

class ExactNeededCard extends StatelessWidget {
  const ExactNeededCard({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(20, 18, 17, 18),
    decoration: BoxDecoration(
      color: ink,
      borderRadius: BorderRadius.circular(25),
    ),
    child: Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .1),
            borderRadius: BorderRadius.circular(15),
          ),
          child: const Icon(Icons.schedule_rounded, color: lime),
        ),
        const SizedBox(width: 13),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Next nudge is paused',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Choose approximate timing or enable exact access.',
                style: TextStyle(
                  color: Color(0xFFBDCCBD),
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: onTap,
          tooltip: 'Review exact timing',
          icon: const Icon(Icons.arrow_forward_rounded, color: lime),
        ),
      ],
    ),
  );
}

class NoCadenceCard extends StatelessWidget {
  const NoCadenceCard({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(20, 18, 17, 18),
    decoration: BoxDecoration(
      color: ink,
      borderRadius: BorderRadius.circular(25),
    ),
    child: Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .1),
            borderRadius: BorderRadius.circular(15),
          ),
          child: const Icon(Icons.tune_rounded, color: lime),
        ),
        const SizedBox(width: 13),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'No occurrence fits the active hours',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Change the interval or daily window.',
                style: TextStyle(
                  color: Color(0xFFBDCCBD),
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: onTap,
          tooltip: 'Review reminders',
          icon: const Icon(Icons.arrow_forward_rounded, color: lime),
        ),
      ],
    ),
  );
}

class NextEventEmptyCard extends StatelessWidget {
  const NextEventEmptyCard({super.key, required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xFFEDE9E1),
    borderRadius: BorderRadius.circular(23),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(23),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Row(
          children: [
            Container(
              width: 41,
              height: 41,
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.event_note_rounded,
                color: Color(0xFF9E775E),
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Next date',
                    style: TextStyle(
                      color: muted,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Nothing saved yet',
                    style: TextStyle(
                      color: ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.add_rounded, color: inkSoft),
          ],
        ),
      ),
    ),
  );
}

class NextEventCard extends StatelessWidget {
  const NextEventCard({super.key, required this.event, required this.now});
  final DateEvent event;
  final DateTime now;
  @override
  Widget build(BuildContext context) {
    final next = event.nextAt(now)!;
    return Container(
      padding: const EdgeInsets.fromLTRB(17, 15, 17, 15),
      decoration: BoxDecoration(
        color: const Color(0xFFEDE9E1),
        borderRadius: BorderRadius.circular(23),
      ),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 48,
            decoration: BoxDecoration(
              color: clay,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'COMING UP',
                  style: TextStyle(
                    color: muted,
                    fontSize: 13,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  event.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  event.allDay
                      ? formatDate(next)
                      : '${formatDate(next)} · ${formatClock(next)}',
                  style: const TextStyle(color: muted, fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                event.countdown(now),
                textAlign: TextAlign.end,
                style: const TextStyle(
                  color: Color(0xFF805F4B),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (event.cycle != EventCycle.once)
                Text(
                  event.cycle.name,
                  style: const TextStyle(color: muted, fontSize: 12),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

String _countdownTo(DateTime at, DateTime now) {
  final duration = at.difference(now);
  if (duration.inDays >= 1) return '${duration.inDays} days';
  if (duration.inHours >= 1) {
    return '${duration.inHours}h ${duration.inMinutes % 60}m';
  }
  return '${duration.inMinutes.clamp(1, 59)}m';
}

String _reminderFinishedStatus(Reminder item, DateTime now) {
  final endDate = item.endDate!;
  if (item.isPastEndDate(now)) return 'Ended ${formatDate(endDate)}';
  final endLabel = compareLocalDates(endDate, now) == 0
      ? 'today'
      : formatDate(endDate);
  return 'No alerts left · ends $endLabel';
}

class SectionHeading extends StatelessWidget {
  const SectionHeading({
    super.key,
    required this.title,
    required this.trailing,
    required this.onTrailing,
  });
  final String title;
  final String trailing;
  final VoidCallback onTrailing;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(title, style: Theme.of(context).textTheme.titleLarge),
      ),
      TextButton(
        onPressed: onTrailing,
        style: TextButton.styleFrom(
          foregroundColor: muted,
          minimumSize: const Size(52, 38),
          padding: const EdgeInsets.symmetric(horizontal: 8),
        ),
        child: Row(
          children: [
            Text(trailing, style: const TextStyle(fontSize: 12)),
            const SizedBox(width: 2),
            const Icon(Icons.arrow_forward_rounded, size: 15),
          ],
        ),
      ),
    ],
  );
}

class ReminderListPage extends StatelessWidget {
  const ReminderListPage({
    super.key,
    required this.reminders,
    required this.now,
    required this.exactUnavailable,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
    required this.onActiveChanged,
  });
  final List<Reminder> reminders;
  final DateTime now;
  final Set<String> exactUnavailable;
  final VoidCallback onAdd;
  final ValueChanged<Reminder> onEdit;
  final ValueChanged<Reminder> onDelete;
  final void Function(Reminder, bool) onActiveChanged;
  @override
  Widget build(BuildContext context) => ListView(
    key: const PageStorageKey('reminders-scroll'),
    padding: const EdgeInsets.fromLTRB(20, 5, 20, 24),
    children: [
      PageTitle(
        eyebrow: 'REPEATING SCHEDULES',
        title: 'Reminders',
        description: 'Set any interval and daily active window.',
      ),
      const SizedBox(height: 17),
      if (reminders.isEmpty)
        EmptyCollection(
          icon: Icons.loop_rounded,
          title: 'Nothing on repeat',
          message: 'Create your first reminder with any interval you choose.',
          action: 'Create a reminder',
          onTap: onAdd,
        )
      else
        ...reminders.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ReminderTile(
              item: item,
              now: now,
              exactUnavailable: exactUnavailable.contains(item.id),
              onTap: () => onEdit(item),
              onDelete: () => onDelete(item),
              onActiveChanged: (value) => onActiveChanged(item, value),
            ),
          ),
        ),
      if (reminders.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: AddRow(label: 'Add another reminder', onTap: onAdd),
        ),
    ],
  );
}

class EventListPage extends StatelessWidget {
  const EventListPage({
    super.key,
    required this.events,
    required this.now,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
  });
  final List<DateEvent> events;
  final DateTime now;
  final VoidCallback onAdd;
  final ValueChanged<DateEvent> onEdit;
  final ValueChanged<DateEvent> onDelete;
  @override
  Widget build(BuildContext context) {
    final sorted = [...events]
      ..sort((a, b) {
        final aNext = a.nextAt(now) ?? DateTime(9999);
        final bNext = b.nextAt(now) ?? DateTime(9999);
        return aNext.compareTo(bNext);
      });
    return ListView(
      key: const PageStorageKey('dates-scroll'),
      padding: const EdgeInsets.fromLTRB(20, 5, 20, 24),
      children: [
        PageTitle(
          eyebrow: 'EVENT DATES',
          title: 'Your dates',
          description: 'Keep birthdays, monthsaries and plans close.',
        ),
        const SizedBox(height: 17),
        if (events.isEmpty)
          EmptyCollection(
            icon: Icons.event_note_rounded,
            title: 'A blank calendar',
            message: 'Keep a date here and let the next reminder come to you.',
            action: 'Add a date',
            onTap: onAdd,
          )
        else
          ...sorted.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: EventTile(
                item: item,
                now: now,
                onTap: () => onEdit(item),
                onDelete: () => onDelete(item),
              ),
            ),
          ),
        if (events.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: AddRow(label: 'Add another date', onTap: onAdd),
          ),
        const SizedBox(height: 16),
        const CalendarNote(),
      ],
    );
  }
}

class PageTitle extends StatelessWidget {
  const PageTitle({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.description,
  });
  final String eyebrow;
  final String title;
  final String description;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        eyebrow,
        style: const TextStyle(
          color: muted,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
        ),
      ),
      const SizedBox(height: 5),
      Text(
        title,
        style: Theme.of(context).textTheme.displayMedium
            ?.copyWith(fontSize: 34),
      ),
      const SizedBox(height: 5),
      Text(description, style: const TextStyle(color: muted, fontSize: 13)),
    ],
  );
}

class EmptyCollection extends StatelessWidget {
  const EmptyCollection({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    required this.action,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String message;
  final String action;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(21, 25, 21, 22),
    decoration: BoxDecoration(
      color: card,
      borderRadius: BorderRadius.circular(25),
      border: Border.all(color: line),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 49,
          height: 49,
          decoration: BoxDecoration(
            color: const Color(0xFFE8EEDD),
            borderRadius: BorderRadius.circular(17),
          ),
          child: Icon(icon, color: ink, size: 23),
        ),
        const SizedBox(height: 15),
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 5),
        Text(
          message,
          style: const TextStyle(color: muted, fontSize: 13, height: 1.4),
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: onTap,
            icon: const Icon(Icons.add_rounded),
            label: Text(action),
          ),
        ),
      ],
    ),
  );
}

class ReminderTile extends StatelessWidget {
  const ReminderTile({
    super.key,
    required this.item,
    required this.now,
    required this.exactUnavailable,
    required this.onTap,
    required this.onDelete,
    required this.onActiveChanged,
  });
  final Reminder item;
  final DateTime now;
  final bool exactUnavailable;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final ValueChanged<bool> onActiveChanged;
  @override
  Widget build(BuildContext context) {
    final next = item.nextAt(now);
    return Material(
      color: card,
      borderRadius: BorderRadius.circular(21),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(21),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(15, 13, 8, 13),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: item.mode == ReminderMode.alarm
                      ? const Color(0xFFF3E6D8)
                      : const Color(0xFFE8EEDD),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(
                  item.mode == ReminderMode.alarm
                      ? Icons.alarm_rounded
                      : Icons.notifications_none_rounded,
                  color: item.mode == ReminderMode.alarm
                      ? const Color(0xFF8A6143)
                      : ink,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      exactUnavailable
                          ? 'Exact access needed · Not scheduled'
                          : !item.active
                          ? '${item.intervalLabel} · Paused'
                          : next == null
                          ? item.endDate != null
                                ? _reminderFinishedStatus(item, now)
                                : 'No occurrence fits active hours'
                          : '${item.intervalLabel} · ${_countdownTo(next, now)}',
                      style: TextStyle(
                        color: exactUnavailable
                            ? const Color(0xFF8A6143)
                            : muted,
                        fontSize: 13,
                      ),
                    ),
                    if (item.activeHours)
                      Text(
                        'Active ${formatMinute(item.windowStartMinute)}–${formatMinute(item.windowEndMinute)}',
                        style: const TextStyle(color: muted, fontSize: 12),
                      ),
                    if (item.endDate != null && next != null)
                      Text(
                        'Ends ${formatDate(item.endDate!)}',
                        style: const TextStyle(color: muted, fontSize: 12),
                      ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: item.active,
                onChanged: onActiveChanged,
                activeThumbColor: ink,
                activeTrackColor: leaf,
                inactiveThumbColor: Colors.white,
                inactiveTrackColor: const Color(0xFFDDE0D8),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              PopupMenuButton<String>(
                tooltip: 'Reminder actions',
                icon: const Icon(
                  Icons.more_horiz_rounded,
                  color: muted,
                  size: 21,
                ),
                onSelected: (value) {
                  if (value == 'edit') onTap();
                  if (value == 'delete') onDelete();
                  if (value == 'pause') onActiveChanged(!item.active);
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(
                    value: 'pause',
                    child: Text(item.active ? 'Pause' : 'Resume'),
                  ),
                  const PopupMenuItem(value: 'delete', child: Text('Remove')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CompactReminderRow extends StatelessWidget {
  const CompactReminderRow({
    super.key,
    required this.item,
    required this.now,
    this.exactUnavailable = false,
  });
  final Reminder item;
  final DateTime now;
  final bool exactUnavailable;
  @override
  Widget build(BuildContext context) {
    final next = item.nextAt(now);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 33,
            height: 33,
            decoration: BoxDecoration(
              color: const Color(0xFFE8EEDD),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              item.mode == ReminderMode.alarm
                  ? Icons.alarm_rounded
                  : Icons.notifications_none_rounded,
              size: 17,
              color: ink,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  exactUnavailable
                      ? 'Exact access needed'
                      : !item.active
                      ? 'Paused'
                      : next == null
                      ? item.endDate != null
                            ? _reminderFinishedStatus(item, now)
                            : 'No occurrence fits active hours'
                      : item.endDate == null
                      ? item.intervalLabel
                      : '${item.intervalLabel} · Ends ${formatDate(item.endDate!)}',
                  style: const TextStyle(color: muted, fontSize: 12),
                ),
              ],
            ),
          ),
          if (!exactUnavailable && item.active && next != null)
            Text(
              _countdownTo(next, now),
              style: const TextStyle(
                color: inkSoft,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            )
          else if (!exactUnavailable && item.active)
            const Text(
              'No occurrence',
              style: TextStyle(
                color: Color(0xFF8A6143),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }
}

class EventTile extends StatelessWidget {
  const EventTile({
    super.key,
    required this.item,
    required this.now,
    required this.onTap,
    required this.onDelete,
  });
  final DateEvent item;
  final DateTime now;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  @override
  Widget build(BuildContext context) {
    final next = item.nextAt(now);
    return Material(
      color: card,
      borderRadius: BorderRadius.circular(21),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(21),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(15, 14, 8, 14),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFFF3E6D8),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Icon(
                  Icons.event_note_rounded,
                  color: Color(0xFF8A6143),
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      next == null
                          ? 'Passed · one-time date'
                          : item.allDay
                          ? formatDate(next)
                          : '${formatDate(next)} · ${formatClock(next)}',
                      style: const TextStyle(color: muted, fontSize: 13),
                    ),
                    Text(
                      '${item.cycle.name} · ${item.countdown(now)}${item.advanceMinutes > 0 ? ' · advance alert' : ''}',
                      style: const TextStyle(
                        color: Color(0xFF8A6143),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Date actions',
                icon: const Icon(
                  Icons.more_horiz_rounded,
                  color: muted,
                  size: 21,
                ),
                onSelected: (value) {
                  if (value == 'edit') onTap();
                  if (value == 'delete') onDelete();
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(value: 'delete', child: Text('Remove')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CompactEventRow extends StatelessWidget {
  const CompactEventRow({super.key, required this.item, required this.now});
  final DateEvent item;
  final DateTime now;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
    decoration: BoxDecoration(
      color: card,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      children: [
        Container(
          width: 33,
          height: 33,
          decoration: BoxDecoration(
            color: const Color(0xFFF3E6D8),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.event_note_rounded,
            size: 17,
            color: Color(0xFF8A6143),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                item.countdown(now),
                style: const TextStyle(color: Color(0xFF8A6143), fontSize: 12),
              ),
            ],
          ),
        ),
        Text(
          item.nextAt(now) == null ? 'Passed' : formatDate(item.nextAt(now)!),
          style: const TextStyle(color: muted, fontSize: 12),
        ),
      ],
    ),
  );
}

String formatMinute(int minute) =>
    formatClock(DateTime(2020, 1, 1, minute ~/ 60, minute % 60));

class AddRow extends StatelessWidget {
  const AddRow({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: onTap,
    icon: const Icon(Icons.add_rounded, size: 19),
    label: Text(label),
  );
}

class CalendarNote extends StatelessWidget {
  const CalendarNote({super.key});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: const Color(0xFFE9EBE4),
      borderRadius: BorderRadius.circular(19),
    ),
    child: const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline_rounded, color: inkSoft, size: 18),
        SizedBox(width: 10),
        Expanded(
          child: Text(
            'Monthly dates keep their original day and use the month’s last day when needed. A Feb 29 yearly date lands on Feb 28 in non-leap years, then returns to Feb 29.',
            style: TextStyle(color: inkSoft, fontSize: 13, height: 1.45),
          ),
        ),
      ],
    ),
  );
}

class ChoiceSheet extends StatelessWidget {
  const ChoiceSheet({
    super.key,
    required this.icon,
    required this.eyebrow,
    required this.title,
    required this.message,
    required this.primaryLabel,
    required this.primaryIcon,
    required this.onPrimary,
    required this.secondaryLabel,
    required this.onSecondary,
    required this.tertiaryLabel,
    required this.onTertiary,
  });
  final IconData icon;
  final String eyebrow;
  final String title;
  final String message;
  final String primaryLabel;
  final IconData primaryIcon;
  final VoidCallback onPrimary;
  final String secondaryLabel;
  final VoidCallback onSecondary;
  final String tertiaryLabel;
  final VoidCallback onTertiary;
  @override
  Widget build(BuildContext context) => SheetFrame(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeading(icon: icon, eyebrow: eyebrow, title: title),
        const SizedBox(height: 10),
        Text(
          message,
          style: const TextStyle(color: muted, fontSize: 13, height: 1.45),
        ),
        const SizedBox(height: 19),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: onPrimary,
            icon: Icon(primaryIcon),
            label: Text(primaryLabel),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: onSecondary,
            child: Text(secondaryLabel),
          ),
        ),
        const SizedBox(height: 2),
        SizedBox(
          width: double.infinity,
          child: TextButton(onPressed: onTertiary, child: Text(tertiaryLabel)),
        ),
      ],
    ),
  );
}

class ConfirmSheet extends StatelessWidget {
  const ConfirmSheet({
    super.key,
    required this.title,
    required this.message,
    required this.confirmLabel,
  });
  final String title;
  final String message;
  final String confirmLabel;
  @override
  Widget build(BuildContext context) => SheetFrame(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeading(
          icon: Icons.delete_outline_rounded,
          eyebrow: 'REMOVE FROM REMIND ME',
          title: title,
        ),
        const SizedBox(height: 10),
        Text(
          message,
          style: const TextStyle(color: muted, fontSize: 13, height: 1.45),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Keep it'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: () => Navigator.pop(context, true),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF914D3C),
                ),
                child: Text(confirmLabel),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class SettingsSheet extends StatelessWidget {
  const SettingsSheet({
    super.key,
    required this.notificationsAllowed,
    required this.exactAllowed,
    required this.notificationChannels,
  });
  final bool notificationsAllowed;
  final bool exactAllowed;
  final Map<String, dynamic> notificationChannels;
  @override
  Widget build(BuildContext context) {
    Map<String, dynamic> channel(String key) {
      final value = notificationChannels[key];
      return value is Map ? Map<String, dynamic>.from(value) : const {};
    }

    String channelDescription(String key) {
      final value = channel(key);
      if (!notificationsAllowed) return 'App notifications are off in Android';
      if (value.isEmpty) return 'Review sound and interruption settings';
      if (value['enabled'] != true) return 'Turned off in Android channel settings';
      final headsUp = value['headsUp'] == true ? 'Heads-up on' : 'Heads-up off';
      final sound = value['sound'] == true ? 'sound on' : 'silent';
      final vibration = value['vibration'] == true ? 'vibration on' : 'no vibration';
      return '$headsUp · $sound · $vibration';
    }

    bool channelAvailable(String key, {required bool needsSound}) {
      final value = channel(key);
      return notificationsAllowed &&
          value['enabled'] == true &&
          value['headsUp'] == true &&
          (!needsSound || value['sound'] == true);
    }

    return SheetFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const SheetHeading(
            icon: Icons.tune_rounded,
            eyebrow: 'PREFERENCES',
            title: 'Settings',
          ),
          const SizedBox(height: 17),
          PermissionRow(
            title: 'Notifications',
            subtitle: notificationsAllowed
                ? 'Allowed by Android'
                : 'Off · alerts cannot appear',
            allowed: notificationsAllowed,
            onTap: () => Navigator.pop(context, 'notifications'),
          ),
          const SizedBox(height: 8),
          PermissionRow(
            title: 'Reminder alerts',
            subtitle: channelDescription('reminders'),
            allowed: channelAvailable('reminders', needsSound: true),
            onTap: () => Navigator.pop(context, 'channel:reminders'),
          ),
          const SizedBox(height: 8),
          PermissionRow(
            title: 'Full-screen alarms and quiet mode',
            subtitle: 'Full-screen access, gaming and manual quiet controls',
            allowed: true,
            onTap: () => Navigator.pop(context, 'alarm-settings'),
          ),
          const SizedBox(height: 8),
          PermissionRow(
            title: 'Alarm fallback alerts',
            subtitle: channelDescription('alarmAlerts'),
            allowed: channelAvailable('alarmAlerts', needsSound: true),
            onTap: () => Navigator.pop(context, 'channel:alarmAlerts'),
          ),
          const SizedBox(height: 8),
          PermissionRow(
            title: 'Ringing controls',
            subtitle: channelDescription('alarmControls'),
            allowed: channelAvailable('alarmControls', needsSound: false),
            onTap: () => Navigator.pop(context, 'channel:alarmControls'),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(3, 8, 3, 12),
            child: Text(
              'Ringing controls are quiet while alarm audio plays. Android may limit heads-up alerts based on your channel and Do Not Disturb settings.',
              style: TextStyle(color: muted, fontSize: 12, height: 1.4),
            ),
          ),
          PermissionRow(
            title: 'Exact alarm timing',
            subtitle: exactAllowed
                ? 'Available on this device'
                : 'Optional for notifications · needed for continuous ringing',
            allowed: exactAllowed,
            onTap: () => Navigator.pop(context, 'exact'),
          ),
          if (!exactAllowed)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextButton.icon(
                onPressed: () => Navigator.pop(context, 'exact-choice'),
                icon: const Icon(Icons.swap_horiz_rounded),
                label: const Text('Review reminders that need exact timing'),
              ),
            ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFE9EBE4),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.calendar_month_rounded, size: 18, color: inkSoft),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Monthly dates use the last day of shorter months while keeping the original day anchor. Feb 29 yearly dates use Feb 28 in non-leap years.',
                    style: TextStyle(color: inkSoft, fontSize: 13, height: 1.45),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Center(
            child: Text(
              'All schedules stay on this device.',
              style: TextStyle(color: muted, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class PermissionRow extends StatelessWidget {
  const PermissionRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.allowed,
    required this.onTap,
  });
  final String title;
  final String subtitle;
  final bool allowed;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xFFF1F2EB),
    borderRadius: BorderRadius.circular(17),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(17),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Icon(
              allowed ? Icons.check_circle_rounded : Icons.info_outline_rounded,
              size: 20,
              color: allowed
                  ? const Color(0xFF58764E)
                  : const Color(0xFF94673D),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(color: muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: muted),
          ],
        ),
      ),
    ),
  );
}

class RingingSheet extends StatefulWidget {
  const RingingSheet({
    super.key,
    required this.alarms,
    required this.onDismiss,
    required this.onSnooze,
  });
  final List<Map<String, String>> alarms;
  final Future<void> Function(String id) onDismiss;
  final Future<bool> Function(String id) onSnooze;

  @override
  State<RingingSheet> createState() => _RingingSheetState();
}

class _RingingSheetState extends State<RingingSheet> {
  late List<Map<String, String>> _alarms;

  @override
  void initState() {
    super.initState();
    _alarms = [...widget.alarms];
  }

  Future<void> _handle(String id, {required bool snooze}) async {
    if (snooze) {
      final saved = await widget.onSnooze(id);
      if (!saved && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Exact access is needed to snooze this reminder.'),
          ),
        );
        return;
      }
    } else {
      await widget.onDismiss(id);
    }
    if (!mounted) return;
    setState(
      () => _alarms = _alarms.where((alarm) => alarm['id'] != id).toList(),
    );
    if (_alarms.isEmpty) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => SheetFrame(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const SheetHeading(
          icon: Icons.alarm_on_rounded,
          eyebrow: 'NEEDS YOUR ATTENTION',
          title: 'An alarm is ringing',
        ),
        const SizedBox(height: 8),
        const Text(
          'Snooze or dismiss each one on its own. Snooze brings it back in 10 minutes.',
          style: TextStyle(color: muted, fontSize: 12, height: 1.4),
        ),
        const SizedBox(height: 14),
        ..._alarms.map(
          (alarm) => Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F2EB),
                borderRadius: BorderRadius.circular(17),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      alarm['title'] ?? 'Reminder',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _handle(alarm['id'] ?? '', snooze: true),
                    child: const Text('Snooze'),
                  ),
                  TextButton(
                    onPressed: () => _handle(alarm['id'] ?? '', snooze: false),
                    child: const Text('Dismiss'),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ),
      ],
    ),
  );
}

class SheetFrame extends StatelessWidget {
  const SheetFrame({super.key, required this.child, this.footer});
  final Widget child;
  final Widget? footer;
  @override
  Widget build(BuildContext context) {
    final constraints = BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * .88,
    );
    final decoration = const BoxDecoration(
      color: paper,
      borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
    );
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    if (footer == null) {
      return Container(
        constraints: constraints,
        padding: EdgeInsets.only(bottom: bottomInset),
        decoration: decoration,
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [_SheetHandle(), const SizedBox(height: 19), child],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      constraints: constraints,
      padding: EdgeInsets.only(bottom: bottomInset),
      decoration: decoration,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: _SheetHandle(),
            ),
            Flexible(
              fit: FlexFit.loose,
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 19, 22, 10),
                  child: child,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 12),
              child: footer,
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 35,
      height: 4,
      decoration: BoxDecoration(
        color: const Color(0xFFD4D8CF),
        borderRadius: BorderRadius.circular(9),
      ),
    ),
  );
}

class SheetHeading extends StatelessWidget {
  const SheetHeading({
    super.key,
    required this.icon,
    required this.eyebrow,
    required this.title,
  });
  final IconData icon;
  final String eyebrow;
  final String title;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 43,
        height: 43,
        decoration: BoxDecoration(
          color: ink,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Icon(icon, color: lime, size: 21),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              eyebrow,
              style: const TextStyle(
                color: muted,
                fontSize: 13,
                letterSpacing: 1,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 3),
            Text(title, style: Theme.of(context).textTheme.titleLarge),
          ],
        ),
      ),
    ],
  );
}
