import 'package:flutter/material.dart';

import 'app.dart';
import 'models.dart';

class ReminderEditor extends StatefulWidget {
  const ReminderEditor({super.key, this.initial});
  final Reminder? initial;

  @override
  State<ReminderEditor> createState() => _ReminderEditorState();
}

class _ReminderEditorState extends State<ReminderEditor> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _amount;
  late DateTime _start;
  late ReminderMode _mode;
  late bool _exact;
  late bool _activeHours;
  late int _windowStart;
  late int _windowEnd;
  late bool _active;
  String _unit = 'hours';
  String? _intervalError;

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
    _mode = item?.mode ?? ReminderMode.notification;
    _exact = item?.exact ?? false;
    _activeHours = item?.activeHours ?? false;
    _windowStart = item?.windowStartMinute ?? 8 * 60;
    _windowEnd = item?.windowEndMinute ?? 22 * 60;
    _active = item?.active ?? true;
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
    return switch (_unit) {
      'days' => value * 1440,
      'hours' => value * 60,
      _ => value,
    };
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
    });
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final interval = _intervalMinutes!;
    if (interval < 5 || interval > 525600) {
      setState(
        () => _intervalError =
            'Choose a repeat interval from 5 minutes to 365 days.',
      );
      return;
    }
    if (_activeHours && _windowStart == _windowEnd) {
      setState(
        () => _intervalError =
            'Choose different start and end times for active hours.',
      );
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
                ? Icons.add_alarm_rounded
                : Icons.edit_calendar_rounded,
            eyebrow: widget.initial == null
                ? 'REPEATING REMINDER'
                : 'EDIT REMINDER',
            title: widget.initial == null ? 'New reminder' : 'Edit reminder',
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
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextFormField(
                  controller: _amount,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() => _intervalError = null),
                  decoration: InputDecoration(
                    hintText: '8',
                    errorText: _intervalError,
                    errorMaxLines: 2,
                  ),
                  validator: (value) =>
                      int.tryParse(value?.trim() ?? '') == null
                      ? 'Enter a number.'
                      : null,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                flex: 2,
                child: SegmentedButton<String>(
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
                    padding: const WidgetStatePropertyAll(
                      EdgeInsets.symmetric(horizontal: 8, vertical: 13),
                    ),
                    textStyle: const WidgetStatePropertyAll(
                      TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                    backgroundColor: WidgetStateProperty.resolveWith(
                      (states) => states.contains(WidgetState.selected)
                          ? const Color(0xFFE3E9D9)
                          : const Color(0xFFF1F2EB),
                    ),
                    side: WidgetStateProperty.all(BorderSide.none),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          const Text(
            'Any whole-number interval · 5 minutes to 365 days.',
            style: TextStyle(color: muted, fontSize: 10),
          ),
          const SizedBox(height: 17),
          const EditorLabel('STARTING FROM'),
          const SizedBox(height: 7),
          Row(
            children: [
              Expanded(
                child: PickRow(
                  icon: Icons.calendar_today_rounded,
                  label: formatDate(_start),
                  onTap: _pickStartDate,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PickRow(
                  icon: Icons.schedule_rounded,
                  label: formatClock(_start),
                  onTap: _pickStartTime,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Repeats stay anchored to this original start time, even when an occurrence falls outside active hours.',
            style: TextStyle(color: muted, fontSize: 10, height: 1.4),
          ),
          const SizedBox(height: 18),
          const EditorLabel('DELIVERY'),
          const SizedBox(height: 7),
          Row(
            children: [
              Expanded(
                child: ModeChoice(
                  selected: _mode == ReminderMode.notification,
                  icon: Icons.notifications_none_rounded,
                  title: 'Notification',
                  subtitle: 'Uses notification sound',
                  onTap: () =>
                      setState(() => _mode = ReminderMode.notification),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ModeChoice(
                  selected: _mode == ReminderMode.alarm,
                  icon: Icons.alarm_rounded,
                  title: 'Alarm',
                  subtitle: 'Looping audio when allowed',
                  onTap: () => setState(() => _mode = ReminderMode.alarm),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          SwitchSetting(
            title: 'Exact timing',
            subtitle: _exact
                ? 'Use Android exact alarms for this reminder.'
                : 'Approximate timing may be delayed by Android.',
            value: _exact,
            onChanged: (value) => setState(() => _exact = value),
          ),
          if (_exact)
            const Padding(
              padding: EdgeInsets.only(left: 15, right: 15, bottom: 2),
              child: Text(
                'If Android has not granted exact access, choose approximate timing or leave this reminder paused.',
                style: TextStyle(color: muted, fontSize: 10, height: 1.4),
              ),
            ),
          if (_mode == ReminderMode.alarm && !_exact)
            const Padding(
              padding: EdgeInsets.only(left: 15, right: 15, bottom: 2),
              child: Text(
                'On Android 12+, approximate delivery uses an audible alarm notification; looping background audio needs exact access and may be blocked by Android.',
                style: TextStyle(color: muted, fontSize: 10, height: 1.4),
              ),
            ),
          const SizedBox(height: 9),
          SwitchSetting(
            title: 'Active hours only',
            subtitle: 'Skip alerts outside this daily window.',
            value: _activeHours,
            onChanged: (value) => setState(() {
              _activeHours = value;
              _intervalError = null;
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
                      style: TextStyle(color: muted, fontSize: 11),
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
              style: TextStyle(color: muted, fontSize: 10),
            ),
          ),
          const SizedBox(height: 19),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _submit,
              icon: Icon(
                widget.initial == null
                    ? Icons.add_rounded
                    : Icons.check_rounded,
              ),
              label: Text(
                widget.initial == null ? 'Save reminder' : 'Save changes',
              ),
            ),
          ),
          const SizedBox(height: 6),
        ],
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
          Row(
            children: [
              Expanded(
                child: CycleChoice(
                  selected: _cycle == EventCycle.once,
                  icon: Icons.looks_one_outlined,
                  title: 'Once',
                  onTap: () => setState(() => _cycle = EventCycle.once),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: CycleChoice(
                  selected: _cycle == EventCycle.monthly,
                  icon: Icons.calendar_month_outlined,
                  title: 'Monthly',
                  onTap: () => setState(() => _cycle = EventCycle.monthly),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: CycleChoice(
                  selected: _cycle == EventCycle.yearly,
                  icon: Icons.cake_outlined,
                  title: 'Yearly',
                  onTap: () => setState(() => _cycle = EventCycle.yearly),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const EditorLabel('WHEN'),
          const SizedBox(height: 7),
          Row(
            children: [
              Expanded(
                child: PickRow(
                  icon: Icons.calendar_today_rounded,
                  label: formatDate(_date),
                  onTap: _pickDate,
                ),
              ),
              if (!_allDay) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: PickRow(
                    icon: Icons.schedule_rounded,
                    label: formatClock(_date),
                    onTap: _pickTime,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 5),
          if (_cycle != EventCycle.once)
            const Text(
              'The original day stays saved. Shorter months use their final date.',
              style: TextStyle(color: muted, fontSize: 10, height: 1.4),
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
              child: Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _advanceAmount,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(hintText: '1'),
                      validator: (value) =>
                          _advanceEnabled &&
                              (int.tryParse(value?.trim() ?? '') ?? 0) <= 0
                          ? 'Enter a positive number.'
                          : null,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    flex: 2,
                    child: SegmentedButton<String>(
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
                          TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
                        ),
                        backgroundColor: WidgetStateProperty.resolveWith(
                          (states) => states.contains(WidgetState.selected)
                              ? const Color(0xFFE3E9D9)
                              : const Color(0xFFF1F2EB),
                        ),
                        side: WidgetStateProperty.all(BorderSide.none),
                      ),
                    ),
                  ),
                ],
              ),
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
      fontSize: 9,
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
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 13),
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
                  fontSize: 11,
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
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: muted, fontSize: 9),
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
                  fontSize: 10,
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
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  color: muted,
                  fontSize: 10,
                  height: 1.35,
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
  );
}
