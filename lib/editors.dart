import 'package:flutter/material.dart';

import 'app.dart';
import 'models.dart';
import 'native_bridge.dart';

class ReminderEditor extends StatefulWidget {
  const ReminderEditor({
    super.key,
    this.initial,
    this.exactAllowed = true,
  });
  final Reminder? initial;
  final bool exactAllowed;

  @override
  State<ReminderEditor> createState() => _ReminderEditorState();
}

class _ReminderEditorState extends State<ReminderEditor> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _amount;
  late DateTime _start;
  DateTime? _endDate;
  late ReminderMode _mode;
  late bool _exact;
  late bool _activeHours;
  late int _windowStart;
  late int _windowEnd;
  late bool _active;
  bool _exactChoiceTouched = false;
  String _unit = 'hours';
  String? _intervalError;
  String? _windowError;
  int _wizardStep = 0;
  bool _advancedOptionsOpen = false;

  @override
  void initState() {
    super.initState();
    final item = widget.initial;
    final suggestedStart = DateTime.now().add(const Duration(hours: 1));
    _title = TextEditingController(text: item?.title ?? '');
    _start =
        item?.startAt ??
        DateTime(
          suggestedStart.year,
          suggestedStart.month,
          suggestedStart.day,
          suggestedStart.hour,
          suggestedStart.minute,
        );
    _endDate = item?.endDate;
    _mode = item?.mode ?? ReminderMode.notification;
    _exact = item?.exact ?? false;
    _activeHours = item?.activeHours ?? false;
    _windowStart = item?.windowStartMinute ?? 8 * 60;
    _windowEnd = item?.windowEndMinute ?? 22 * 60;
    _active = item?.active ?? true;
    _advancedOptionsOpen =
        item != null && (item.exact || item.activeHours || !item.active);
    final minutes = item?.intervalMinutes;
    if (minutes == null) {
      _unit = 'hours';
      _amount = TextEditingController();
    } else if (minutes >= 1440 && minutes % 1440 == 0) {
      _unit = 'days';
      _amount = TextEditingController(text: '${minutes ~/ 1440}');
    } else if (minutes >= 60 && minutes % 60 == 0) {
      _unit = 'hours';
      _amount = TextEditingController(text: '${minutes ~/ 60}');
    } else {
      _unit = 'minutes';
      _amount = TextEditingController(text: '$minutes');
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    super.dispose();
  }

  int? get _intervalMinutes {
    final value = int.tryParse(_amount.text.trim());
    if (value == null || value <= 0) return null;
    final multiplier = switch (_unit) {
      'days' => 1440,
      'hours' => 60,
      _ => 1,
    };
    if (value > 525600 ~/ multiplier) return null;
    return value * multiplier;
  }

  String get _intervalSummary {
    final value = _amount.text.trim();
    if (value.isEmpty) return 'a custom interval';
    final unit = switch (_unit) {
      'minutes' => int.tryParse(value) == 1 ? 'minute' : 'minutes',
      'hours' => int.tryParse(value) == 1 ? 'hour' : 'hours',
      _ => int.tryParse(value) == 1 ? 'day' : 'days',
    };
    return '$value $unit';
  }

  String get _advancedSummary => [
    _exact ? 'Exact timing' : 'Approximate timing',
    _activeHours
        ? 'Active ${formatMinute(_windowStart)}–${formatMinute(_windowEnd)}'
        : 'All day',
    if (!_active) 'Paused',
  ].join(' · ');

  bool get _endDateInvalid =>
      _endDate != null && compareLocalDates(_endDate!, _start) < 0;

  Widget _intervalControls() {
    final amount = TextFormField(
      controller: _amount,
      keyboardType: TextInputType.number,
      onChanged: (_) => setState(() => _intervalError = null),
      decoration: InputDecoration(
        hintText: '8',
        errorText: _intervalError,
        errorMaxLines: 2,
      ),
      validator: (value) =>
          int.tryParse(value?.trim() ?? '') == null ? 'Enter a number.' : null,
    );
    final unit = SegmentedButton<String>(
      segments: const [
        ButtonSegment(value: 'minutes', label: Text('min')),
        ButtonSegment(value: 'hours', label: Text('hr')),
        ButtonSegment(value: 'days', label: Text('days')),
      ],
      selected: {_unit},
      showSelectedIcon: false,
      onSelectionChanged: (value) => setState(() {
        _unit = value.first;
        _intervalError = null;
      }),
      style: ButtonStyle(
        visualDensity: VisualDensity.compact,
        minimumSize: const WidgetStatePropertyAll(Size(0, 52)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        ),
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? const Color(0xFFE3E9D9)
              : const Color(0xFFF1F2EB),
        ),
        side: WidgetStateProperty.all(BorderSide.none),
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final stack =
            constraints.maxWidth < 330 ||
            MediaQuery.textScalerOf(context).scale(1) > 1.25;
        if (stack) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [amount, const SizedBox(height: 9), unit],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: amount),
            const SizedBox(width: 9),
            Expanded(flex: 2, child: unit),
          ],
        );
      },
    );
  }

  Widget _startControls() => LayoutBuilder(
    builder: (context, constraints) {
      final stack =
          constraints.maxWidth < 350 ||
          MediaQuery.textScalerOf(context).scale(1) > 1.25;
      final itemWidth = stack
          ? constraints.maxWidth
          : (constraints.maxWidth - 9) / 2;
      return Wrap(
        spacing: 9,
        runSpacing: 9,
        children: [
          SizedBox(
            width: itemWidth,
            child: PickRow(
              icon: Icons.calendar_today_rounded,
              label: formatDate(_start),
              onTap: _pickStartDate,
            ),
          ),
          SizedBox(
            width: itemWidth,
            child: PickRow(
              icon: Icons.schedule_rounded,
              label: formatClock(_start),
              onTap: _pickStartTime,
            ),
          ),
        ],
      );
    },
  );

  Widget _deliveryChoices() => LayoutBuilder(
    builder: (context, constraints) {
      final stack =
          constraints.maxWidth < 380 ||
          MediaQuery.textScalerOf(context).scale(1) > 1.25;
      final itemWidth = stack
          ? constraints.maxWidth
          : (constraints.maxWidth - 10) / 2;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          SizedBox(
            width: itemWidth,
            child: ModeChoice(
              selected: _mode == ReminderMode.notification,
              icon: Icons.notifications_none_rounded,
              title: 'Notification',
              subtitle: 'A single alert',
              onTap: () => _selectMode(ReminderMode.notification),
            ),
          ),
          SizedBox(
            width: itemWidth,
            child: ModeChoice(
              selected: _mode == ReminderMode.alarm,
              icon: Icons.alarm_rounded,
              title: 'Alarm',
              subtitle: 'Rings until you act',
              onTap: () => _selectMode(ReminderMode.alarm),
            ),
          ),
        ],
      );
    },
  );

  void _selectMode(ReminderMode mode) {
    setState(() {
      _mode = mode;
      if (widget.initial == null && !_exactChoiceTouched) {
        _exact = mode == ReminderMode.alarm;
      }
    });
  }

  void _chooseExactTiming(bool value) {
    setState(() {
      _exact = value;
      _exactChoiceTouched = true;
    });
  }

  Future<void> _upgradeAlarmTiming() async {
    _chooseExactTiming(true);
    if (!widget.exactAllowed) await NativeBridge.openExactAlarmSettings();
  }

  Widget _alarmGuidance() => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: const Color(0xFFE9EFDF),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.alarm_rounded, color: inkSoft, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _exact
                    ? widget.exactAllowed
                          ? 'Exact timing is selected for continuous alarm audio. Android may still limit alerts through your system settings.'
                          : 'Continuous ringing needs exact alarm access on Android 12+. If access stays off, Android will use a single audible alert.'
                    : 'Approximate timing uses a single audible alert on Android 12+. Choose exact timing for continuous ringing.',
                style: const TextStyle(color: inkSoft, fontSize: 13, height: 1.45),
              ),
            ),
          ],
        ),
        if (!_exact || !widget.exactAllowed)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: 28, top: 7),
              child: TextButton.icon(
                onPressed: _upgradeAlarmTiming,
                icon: Icon(
                  widget.exactAllowed ? Icons.swap_horiz_rounded : Icons.settings_outlined,
                ),
                label: Text(
                  widget.exactAllowed ? 'Use exact timing' : 'Enable exact alarm access',
                ),
              ),
            ),
          ),
      ],
    ),
  );

  void _continueToDelivery() {
    if (!_formKey.currentState!.validate()) return;
    if (_endDateInvalid) return;
    final interval = _intervalMinutes;
    if (interval == null || interval < 5 || interval > 525600) {
      setState(
        () => _intervalError = 'Choose an interval from 5 minutes to 365 days.',
      );
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _wizardStep = 1);
  }

  Future<void> _pickStartDate() async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateTime(now.year - 50),
      lastDate: DateTime(now.year + 50),
      helpText: 'WHEN SHOULD IT BEGIN?',
      cancelText: 'CANCEL',
      confirmText: 'SET DATE',
    );
    if (selected == null || !mounted) return;
    setState(
      () => _start = DateTime(
        selected.year,
        selected.month,
        selected.day,
        _start.hour,
        _start.minute,
      ),
    );
  }

  Future<void> _pickEndDate() async {
    final firstDate = dateAtMidnight(_start);
    final today = DateTime.now();
    final suggestedLastDate = DateTime(today.year + 50, 12, 31);
    final lastDate = compareLocalDates(firstDate, suggestedLastDate) > 0
        ? firstDate
        : suggestedLastDate;
    final initialDate =
        _endDate != null && compareLocalDates(_endDate!, firstDate) >= 0
        ? dateAtMidnight(_endDate!)
        : firstDate;
    final selected = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: 'LAST DAY TO REMIND',
      cancelText: 'CANCEL',
      confirmText: 'SET END DATE',
    );
    if (selected == null || !mounted) return;
    setState(() => _endDate = dateAtMidnight(selected));
  }

  Widget _endDateControls() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const EditorLabel('ENDS (OPTIONAL)'),
      const SizedBox(height: 7),
      LayoutBuilder(
        builder: (context, constraints) {
          final compact =
              constraints.maxWidth < 350 ||
              MediaQuery.textScalerOf(context).scale(1) > 1.2;
          final pickerWidth = _endDate == null || compact
              ? constraints.maxWidth
              : constraints.maxWidth - 92;
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: pickerWidth,
                child: PickRow(
                  icon: Icons.event_busy_outlined,
                  label: _endDate == null
                      ? 'No end date'
                      : formatDate(_endDate!),
                  onTap: _pickEndDate,
                ),
              ),
              if (_endDate != null)
                TextButton.icon(
                  onPressed: () => setState(() => _endDate = null),
                  icon: const Icon(Icons.close_rounded, size: 18),
                  label: const Text('Remove'),
                ),
            ],
          );
        },
      ),
      if (_endDateInvalid)
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text(
            'End date must be the start date or later.',
            style: TextStyle(color: Color(0xFFB94D3C), fontSize: 13),
          ),
        )
      else if (_endDate != null)
        const Padding(
          padding: EdgeInsets.only(top: 5),
          child: Text(
            'The final calendar day is included.',
            style: TextStyle(color: muted, fontSize: 12),
          ),
        ),
    ],
  );

  Future<void> _pickStartTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_start),
      helpText: 'CHOOSE START TIME',
      cancelText: 'CANCEL',
      confirmText: 'SET TIME',
    );
    if (selected == null || !mounted) return;
    setState(
      () => _start = DateTime(
        _start.year,
        _start.month,
        _start.day,
        selected.hour,
        selected.minute,
      ),
    );
  }

  Future<void> _pickWindow(bool start) async {
    final current = start ? _windowStart : _windowEnd;
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
      helpText: start ? 'ACTIVE HOURS BEGIN' : 'ACTIVE HOURS END',
      cancelText: 'CANCEL',
      confirmText: 'SET TIME',
    );
    if (selected == null || !mounted) return;
    setState(() {
      final value = selected.hour * 60 + selected.minute;
      if (start) {
        _windowStart = value;
      } else {
        _windowEnd = value;
      }
      _windowError = null;
    });
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    if (_endDateInvalid) return;
    final interval = _intervalMinutes;
    if (interval == null || interval < 5 || interval > 525600) {
      setState(
        () => _intervalError =
            'Choose a repeat interval from 5 minutes to 365 days.',
      );
      return;
    }
    if (_activeHours && _windowStart == _windowEnd) {
      setState(() => _windowError = 'Choose different start and end times.');
      return;
    }
    Navigator.pop(
      context,
      Reminder(
        id:
            widget.initial?.id ??
            DateTime.now().microsecondsSinceEpoch.toString(),
        title: _title.text.trim(),
        intervalMinutes: interval,
        startAt: _start,
        mode: _mode,
        exact: _exact,
        activeHours: _activeHours,
        windowStartMinute: _windowStart,
        windowEndMinute: _windowEnd,
        active: _active,
        endDate: _endDate,
      ),
    );
  }

  Widget _buildGuidedFlow() => SheetFrame(
    footer: Row(
      children: [
        if (_wizardStep == 0) ...[
          Expanded(
            child: OutlinedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton.icon(
              onPressed: _continueToDelivery,
              icon: const Icon(Icons.arrow_forward_rounded),
              label: const Text('Next'),
            ),
          ),
        ] else ...[
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => setState(() => _wizardStep = 0),
              icon: const Icon(Icons.arrow_back_rounded),
              label: const Text('Back'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton.icon(
              onPressed: _submit,
              icon: const Icon(Icons.check_rounded),
              label: const Text('Save reminder'),
            ),
          ),
        ],
      ],
    ),
    child: Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetHeading(
            icon: Icons.add_alarm_rounded,
            eyebrow: 'NEW REMINDER · STEP ${_wizardStep + 1} OF 2',
            title: _wizardStep == 0 ? 'Set the rhythm' : 'Choose your alert',
          ),
          const SizedBox(height: 16),
          _WizardProgress(currentStep: _wizardStep),
          const SizedBox(height: 22),
          if (_wizardStep == 0) ..._timingStep(),
          if (_wizardStep == 1) ..._deliveryStep(),
          const SizedBox(height: 12),
        ],
      ),
    ),
  );

  Widget _buildEditingForm() => SheetFrame(
    child: Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const SheetHeading(
            icon: Icons.edit_calendar_rounded,
            eyebrow: 'EDIT REMINDER',
            title: 'Edit reminder',
          ),
          const SizedBox(height: 19),
          const EditorLabel('REMIND ME TO'),
          const SizedBox(height: 7),
          TextFormField(
            controller: _title,
            autofocus: false,
            textCapitalization: TextCapitalization.sentences,
            maxLength: 80,
            decoration: const InputDecoration(
              hintText: 'e.g. Take a stretch break',
              counterText: '',
            ),
            validator: (value) => (value == null || value.trim().isEmpty)
                ? 'Give this reminder a name.'
                : null,
          ),
          const SizedBox(height: 17),
          const EditorLabel('REPEAT EVERY'),
          const SizedBox(height: 7),
          _intervalControls(),
          const SizedBox(height: 7),
          const Text(
            'Any whole-number interval · 5 minutes to 365 days.',
            style: TextStyle(color: muted, fontSize: 12),
          ),
          const SizedBox(height: 17),
          const EditorLabel('STARTING FROM'),
          const SizedBox(height: 7),
          _startControls(),
          const SizedBox(height: 4),
          const Text(
            'Repeats stay anchored to this original start time, even when an occurrence falls outside active hours.',
            style: TextStyle(color: muted, fontSize: 12, height: 1.4),
          ),
          const SizedBox(height: 16),
          _endDateControls(),
          const SizedBox(height: 18),
          const EditorLabel('DELIVERY'),
          const SizedBox(height: 7),
          _deliveryChoices(),
          if (_mode == ReminderMode.alarm) ...[
            const SizedBox(height: 10),
            _alarmGuidance(),
          ],
          const SizedBox(height: 13),
          _MoreOptionsDisclosure(
            expanded: _advancedOptionsOpen,
            summary: _advancedSummary,
            onTap: () =>
                setState(() => _advancedOptionsOpen = !_advancedOptionsOpen),
          ),
          if (_advancedOptionsOpen) ...[
            const SizedBox(height: 8),
            SwitchSetting(
              title: 'Exact timing',
              subtitle: _exact
                  ? 'Use Android exact alarms for this reminder.'
                  : 'Approximate timing may be delayed by Android.',
              value: _exact,
              onChanged: _chooseExactTiming,
            ),
            const SizedBox(height: 9),
            SwitchSetting(
              title: 'Active hours only',
              subtitle: 'Skip alerts outside this daily window.',
              value: _activeHours,
              onChanged: (value) => setState(() {
                _activeHours = value;
                _windowError = null;
              }),
            ),
            if (_activeHours)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 1, 14, 9),
                child: Row(
                  children: [
                    Expanded(
                      child: PickRow(
                        icon: Icons.wb_twilight_rounded,
                        label: formatMinute(_windowStart),
                        onTap: () => _pickWindow(true),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        'to',
                        style: TextStyle(color: muted, fontSize: 13),
                      ),
                    ),
                    Expanded(
                      child: PickRow(
                        icon: Icons.nights_stay_outlined,
                        label: formatMinute(_windowEnd),
                        onTap: () => _pickWindow(false),
                      ),
                    ),
                  ],
                ),
              ),
            if (_windowError != null)
              Padding(
                padding: const EdgeInsets.only(left: 15, bottom: 6),
                child: Text(
                  _windowError!,
                  style: const TextStyle(
                    color: Color(0xFFB94D3C),
                    fontSize: 13,
                  ),
                ),
              ),
            SwitchSetting(
              title: 'Reminder is active',
              subtitle: 'Pause it any time without deleting it.',
              value: _active,
              onChanged: (value) => setState(() => _active = value),
            ),
            const SizedBox(height: 2),
            const Padding(
              padding: EdgeInsets.only(left: 15),
              child: Text(
                'Snooze from the notification for 10 minutes.',
                style: TextStyle(color: muted, fontSize: 12),
              ),
            ),
          ],
          const SizedBox(height: 19),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _submit,
              icon: Icon(Icons.check_rounded),
              label: const Text('Save changes'),
            ),
          ),
          const SizedBox(height: 6),
        ],
      ),
    ),
  );

  List<Widget> _timingStep() => [
    const EditorLabel('REMIND ME TO'),
    const SizedBox(height: 7),
    TextFormField(
      controller: _title,
      textCapitalization: TextCapitalization.sentences,
      maxLength: 80,
      decoration: const InputDecoration(
        hintText: 'e.g. Take a stretch break',
        counterText: '',
      ),
      validator: (value) => (value == null || value.trim().isEmpty)
          ? 'Give this reminder a name.'
          : null,
    ),
    const SizedBox(height: 19),
    const EditorLabel('REPEAT EVERY'),
    const SizedBox(height: 7),
    _intervalControls(),
    const SizedBox(height: 7),
    const Text(
      'From 5 minutes to 365 days. Each alert stays anchored to this start time.',
      style: TextStyle(color: muted, fontSize: 13, height: 1.4),
    ),
    const SizedBox(height: 20),
    const EditorLabel('STARTING FROM'),
    const SizedBox(height: 7),
    _startControls(),
    const SizedBox(height: 6),
    _endDateControls(),
    const SizedBox(height: 12),
    Text(
      'Next: $_intervalSummary · starting ${formatDate(_start)} at ${formatClock(_start)}',
      style: Theme.of(context).textTheme.bodyMedium
          ?.copyWith(color: inkSoft, fontWeight: FontWeight.w500),
    ),
    if (_endDate != null)
      Text(
        'Ends ${formatDate(_endDate!)} inclusive',
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: inkSoft),
      ),
  ];

  List<Widget> _deliveryStep() => [
    Text(
      'Choose how you want to hear from Remind Me.',
      style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: muted),
    ),
    const SizedBox(height: 16),
    _deliveryChoices(),
    if (_mode == ReminderMode.alarm) ...[
      const SizedBox(height: 12),
      _alarmGuidance(),
    ],
    const SizedBox(height: 17),
    Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFE9EFDF),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.event_available_rounded, color: inkSoft, size: 22),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              '${_title.text.trim().isEmpty ? 'Your reminder' : _title.text.trim()} · every $_intervalSummary, starting ${formatDate(_start)} at ${formatClock(_start)}${_endDate == null ? '' : ', through ${formatDate(_endDate!)} inclusive'}.',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: inkSoft, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    ),
    const SizedBox(height: 16),
    _MoreOptionsDisclosure(
      expanded: _advancedOptionsOpen,
      summary:
          '${_exact ? 'Exact timing' : 'Approximate timing'} · ${_activeHours ? 'Active hours' : 'All day'}',
      onTap: () => setState(() => _advancedOptionsOpen = !_advancedOptionsOpen),
    ),
    if (_advancedOptionsOpen) ...[
      const SizedBox(height: 8),
      SwitchSetting(
        title: 'Exact timing',
        subtitle: 'Ask Android to deliver as close to the set time as allowed.',
        value: _exact,
        onChanged: _chooseExactTiming,
      ),
      SwitchSetting(
        title: 'Active hours only',
        subtitle: 'Skip occurrences outside a daily window.',
        value: _activeHours,
        onChanged: (value) => setState(() {
          _activeHours = value;
          _windowError = null;
        }),
      ),
      if (_activeHours)
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 2, 2, 10),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              PickRow(
                icon: Icons.wb_twilight_rounded,
                label: 'From ${formatMinute(_windowStart)}',
                onTap: () => _pickWindow(true),
              ),
              PickRow(
                icon: Icons.nights_stay_outlined,
                label: 'Until ${formatMinute(_windowEnd)}',
                onTap: () => _pickWindow(false),
              ),
            ],
          ),
        ),
      if (_windowError != null)
        Padding(
          padding: const EdgeInsets.only(left: 4, top: 2),
          child: Text(
            _windowError!,
            style: const TextStyle(color: Color(0xFFB94D3C), fontSize: 13),
          ),
        ),
    ],
  ];

  @override
  Widget build(BuildContext context) =>
      widget.initial == null ? _buildGuidedFlow() : _buildEditingForm();
}

class _WizardProgress extends StatelessWidget {
  const _WizardProgress({required this.currentStep});

  final int currentStep;

  @override
  Widget build(BuildContext context) {
    final label = currentStep == 0 ? 'Timing' : 'Delivery';
    return Semantics(
      label: 'Step ${currentStep + 1} of 2: $label',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '1  Timing',
                    style: Theme.of(context).textTheme.labelLarge
                        ?.copyWith(color: currentStep == 0 ? ink : muted),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '2  Delivery',
                    textAlign: TextAlign.end,
                    style: Theme.of(context).textTheme.labelLarge
                        ?.copyWith(color: currentStep == 1 ? ink : muted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: currentStep == 0 ? .5 : 1,
                minHeight: 6,
                backgroundColor: const Color(0xFFE1E5DC),
                color: ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MoreOptionsDisclosure extends StatelessWidget {
  const _MoreOptionsDisclosure({
    required this.expanded,
    required this.summary,
    required this.onTap,
  });

  final bool expanded;
  final String summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    expanded: expanded,
    label: 'More options. $summary',
    child: Material(
      color: card,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
          child: Row(
            children: [
              const Icon(Icons.tune_rounded, color: inkSoft, size: 21),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'More options',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(summary, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              Icon(
                expanded
                    ? Icons.expand_less_rounded
                    : Icons.expand_more_rounded,
                color: inkSoft,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class EventEditor extends StatefulWidget {
  const EventEditor({super.key, this.initial});
  final DateEvent? initial;
  @override
  State<EventEditor> createState() => _EventEditorState();
}

class _EventEditorState extends State<EventEditor> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _advanceAmount;
  late DateTime _date;
  late EventCycle _cycle;
  late bool _allDay;
  late bool _advanceEnabled;
  String _advanceUnit = 'days';

  @override
  void initState() {
    super.initState();
    final event = widget.initial;
    final suggestedDate = DateTime.now().add(const Duration(days: 1));
    _title = TextEditingController(text: event?.title ?? '');
    _date =
        event?.dateAt ??
        DateTime(
          suggestedDate.year,
          suggestedDate.month,
          suggestedDate.day,
          suggestedDate.hour,
          suggestedDate.minute,
        );
    _cycle = event?.cycle ?? EventCycle.once;
    _allDay = event?.allDay ?? true;
    _advanceEnabled = (event?.advanceMinutes ?? 0) > 0;
    final advance = event?.advanceMinutes ?? 1440;
    if (advance >= 10080 && advance % 10080 == 0) {
      _advanceUnit = 'weeks';
      _advanceAmount = TextEditingController(text: '${advance ~/ 10080}');
    } else if (advance >= 1440 && advance % 1440 == 0) {
      _advanceUnit = 'days';
      _advanceAmount = TextEditingController(text: '${advance ~/ 1440}');
    } else if (advance >= 60 && advance % 60 == 0) {
      _advanceUnit = 'hours';
      _advanceAmount = TextEditingController(text: '${advance ~/ 60}');
    } else {
      _advanceUnit = 'minutes';
      _advanceAmount = TextEditingController(text: '$advance');
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _advanceAmount.dispose();
    super.dispose();
  }

  int? get _advanceMinutes {
    final value = int.tryParse(_advanceAmount.text.trim());
    if (value == null || value <= 0) return null;
    return switch (_advanceUnit) {
      'weeks' => value * 10080,
      'days' => value * 1440,
      'hours' => value * 60,
      _ => value,
    };
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 50),
      lastDate: DateTime(now.year + 100),
      helpText: _cycle == EventCycle.once
          ? 'CHOOSE THE DATE'
          : 'CHOOSE THE ORIGINAL DATE',
      cancelText: 'CANCEL',
      confirmText: 'SET DATE',
    );
    if (selected == null || !mounted) return;
    setState(
      () => _date = DateTime(
        selected.year,
        selected.month,
        selected.day,
        _date.hour,
        _date.minute,
      ),
    );
  }

  Future<void> _pickTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_date),
      helpText: 'CHOOSE EVENT TIME',
      cancelText: 'CANCEL',
      confirmText: 'SET TIME',
    );
    if (selected == null || !mounted) return;
    setState(
      () => _date = DateTime(
        _date.year,
        _date.month,
        _date.day,
        selected.hour,
        selected.minute,
      ),
    );
  }

  Widget _cycleChoices() => LayoutBuilder(
    builder: (context, constraints) {
      final stack =
          constraints.maxWidth < 300 ||
          MediaQuery.textScalerOf(context).scale(1) > 1.2;
      final itemWidth = stack
          ? constraints.maxWidth
          : (constraints.maxWidth - 14) / 3;
      return Wrap(
        spacing: 7,
        runSpacing: 7,
        children: [
          SizedBox(
            width: itemWidth,
            child: CycleChoice(
              selected: _cycle == EventCycle.once,
              icon: Icons.looks_one_outlined,
              title: 'Once',
              onTap: () => setState(() => _cycle = EventCycle.once),
            ),
          ),
          SizedBox(
            width: itemWidth,
            child: CycleChoice(
              selected: _cycle == EventCycle.monthly,
              icon: Icons.calendar_month_outlined,
              title: 'Monthly',
              onTap: () => setState(() => _cycle = EventCycle.monthly),
            ),
          ),
          SizedBox(
            width: itemWidth,
            child: CycleChoice(
              selected: _cycle == EventCycle.yearly,
              icon: Icons.cake_outlined,
              title: 'Yearly',
              onTap: () => setState(() => _cycle = EventCycle.yearly),
            ),
          ),
        ],
      );
    },
  );

  Widget _eventDateControls() => LayoutBuilder(
    builder: (context, constraints) {
      final stack =
          constraints.maxWidth < 380 ||
          MediaQuery.textScalerOf(context).scale(1) > 1.2;
      final itemWidth = _allDay || stack
          ? constraints.maxWidth
          : (constraints.maxWidth - 8) / 2;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          SizedBox(
            width: itemWidth,
            child: PickRow(
              icon: Icons.calendar_today_rounded,
              label: formatDate(_date),
              onTap: _pickDate,
            ),
          ),
          if (!_allDay)
            SizedBox(
              width: itemWidth,
              child: PickRow(
                icon: Icons.schedule_rounded,
                label: formatClock(_date),
                onTap: _pickTime,
              ),
            ),
        ],
      );
    },
  );

  Widget _advanceControls() => LayoutBuilder(
    builder: (context, constraints) {
      final stack =
          constraints.maxWidth < 380 ||
          MediaQuery.textScalerOf(context).scale(1) > 1.2;
      final amount = TextFormField(
        controller: _advanceAmount,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(hintText: '1'),
        validator: (value) =>
            _advanceEnabled && (int.tryParse(value?.trim() ?? '') ?? 0) <= 0
            ? 'Enter a positive number.'
            : null,
      );
      final units = SegmentedButton<String>(
        segments: const [
          ButtonSegment(value: 'minutes', label: Text('min')),
          ButtonSegment(value: 'hours', label: Text('hr')),
          ButtonSegment(value: 'days', label: Text('days')),
          ButtonSegment(value: 'weeks', label: Text('wk')),
        ],
        selected: {_advanceUnit},
        showSelectedIcon: false,
        onSelectionChanged: (value) =>
            setState(() => _advanceUnit = value.first),
        style: ButtonStyle(
          visualDensity: VisualDensity.compact,
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 6, vertical: 12),
          ),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? const Color(0xFFE3E9D9)
                : const Color(0xFFF1F2EB),
          ),
          side: WidgetStateProperty.all(BorderSide.none),
        ),
      );
      if (stack) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [amount, const SizedBox(height: 9), units],
        );
      }
      return Row(
        children: [
          Expanded(child: amount),
          const SizedBox(width: 9),
          Expanded(flex: 2, child: units),
        ],
      );
    },
  );

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final advance = _advanceEnabled ? _advanceMinutes : 0;
    if (_advanceEnabled && (advance == null || advance > 525600)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Choose an advance alert from 1 minute to 365 days.'),
        ),
      );
      return;
    }
    final dateAt = _allDay
        ? DateTime(_date.year, _date.month, _date.day)
        : _date;
    Navigator.pop(
      context,
      DateEvent(
        id:
            widget.initial?.id ??
            DateTime.now().microsecondsSinceEpoch.toString(),
        title: _title.text.trim(),
        dateAt: dateAt,
        cycle: _cycle,
        allDay: _allDay,
        advanceMinutes: advance ?? 0,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SheetFrame(
    child: Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetHeading(
            icon: widget.initial == null
                ? Icons.event_available_rounded
                : Icons.edit_calendar_rounded,
            eyebrow: widget.initial == null ? 'EVENT DATE' : 'EDIT DATE',
            title: widget.initial == null ? 'New date' : 'Edit date',
          ),
          const SizedBox(height: 19),
          const EditorLabel('NAME THIS DATE'),
          const SizedBox(height: 7),
          TextFormField(
            controller: _title,
            textCapitalization: TextCapitalization.sentences,
            maxLength: 80,
            decoration: const InputDecoration(
              hintText: 'Birthday, monthsary, plans…',
              counterText: '',
            ),
            validator: (value) => (value == null || value.trim().isEmpty)
                ? 'Give this date a name.'
                : null,
          ),
          const SizedBox(height: 17),
          const EditorLabel('REPEATS'),
          const SizedBox(height: 7),
          _cycleChoices(),
          const SizedBox(height: 18),
          const EditorLabel('WHEN'),
          const SizedBox(height: 7),
          _eventDateControls(),
          const SizedBox(height: 5),
          if (_cycle != EventCycle.once)
            const Text(
              'The original day stays saved. Shorter months use their final date.',
              style: TextStyle(color: muted, fontSize: 12, height: 1.4),
            ),
          SwitchSetting(
            title: 'All day',
            subtitle: _allDay
                ? 'Show “Today” on the event date.'
                : 'Show hours and minutes as it gets closer.',
            value: _allDay,
            onChanged: (value) => setState(() => _allDay = value),
          ),
          const SizedBox(height: 8),
          SwitchSetting(
            title: 'Advance alert',
            subtitle: _advanceEnabled
                ? 'One alert before each occurrence.'
                : 'No alert before this date.',
            value: _advanceEnabled,
            onChanged: (value) => setState(() => _advanceEnabled = value),
          ),
          if (_advanceEnabled)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 2, 14, 3),
              child: _advanceControls(),
            ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _submit,
              icon: Icon(
                widget.initial == null
                    ? Icons.bookmark_add_outlined
                    : Icons.check_rounded,
              ),
              label: Text(
                widget.initial == null ? 'Save date' : 'Save changes',
              ),
            ),
          ),
          const SizedBox(height: 6),
        ],
      ),
    ),
  );
}

class EditorLabel extends StatelessWidget {
  const EditorLabel(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      color: muted,
      fontSize: 13,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.05,
    ),
  );
}

class PickRow extends StatelessWidget {
  const PickRow({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xFFF1F2EB),
    borderRadius: BorderRadius.circular(15),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 15),
        child: Row(
          children: [
            Icon(icon, size: 17, color: inkSoft),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const Icon(Icons.expand_more_rounded, size: 17, color: muted),
          ],
        ),
      ),
    ),
  );
}

class ModeChoice extends StatelessWidget {
  const ModeChoice({
    super.key,
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: '$title. $subtitle',
    child: Material(
      color: selected ? const Color(0xFFE3E9D9) : const Color(0xFFF1F2EB),
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            border: Border.all(
              color: selected ? const Color(0xFF91A77A) : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: ink, size: 19),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class CycleChoice extends StatelessWidget {
  const CycleChoice({
    super.key,
    required this.selected,
    required this.icon,
    required this.title,
    required this.onTap,
  });
  final bool selected;
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: title,
    child: Material(
      color: selected ? const Color(0xFFE3E9D9) : const Color(0xFFF1F2EB),
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: selected ? const Color(0xFF91A77A) : Colors.transparent,
            ),
          ),
          child: Column(
            children: [
              Icon(icon, size: 18, color: inkSoft),
              const SizedBox(height: 4),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class SwitchSetting extends StatelessWidget {
  const SwitchSetting({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => Semantics(
    label: title,
    value: value ? 'On' : 'Off',
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: muted,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 7),
          Switch.adaptive(
            value: value,
            onChanged: onChanged,
            activeThumbColor: ink,
            activeTrackColor: leaf,
            inactiveThumbColor: Colors.white,
            inactiveTrackColor: const Color(0xFFDDE0D8),
          ),
        ],
      ),
    ),
  );
}
