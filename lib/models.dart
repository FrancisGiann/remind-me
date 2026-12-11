const emptyScheduleJson = '{"version":1,"reminders":[],"events":[]}';

enum ReminderMode { notification, alarm }

class Reminder {
  const Reminder({
    required this.id,
    required this.title,
    required this.intervalMinutes,
    required this.startAt,
    required this.mode,
    required this.exact,
    required this.activeHours,
    required this.windowStartMinute,
    required this.windowEndMinute,
    required this.active,
    this.endDate,
  });

  final String id;
  final String title;
  final int intervalMinutes;
  final DateTime startAt;
  final ReminderMode mode;
  final bool exact;
  final bool activeHours;
  final int windowStartMinute;
  final int windowEndMinute;
  final bool active;
  final DateTime? endDate;

  Reminder copyWith({
    String? id,
    String? title,
    int? intervalMinutes,
    DateTime? startAt,
    ReminderMode? mode,
    bool? exact,
    bool? activeHours,
    int? windowStartMinute,
    int? windowEndMinute,
    bool? active,
    DateTime? endDate,
    bool clearEndDate = false,
  }) => Reminder(
    id: id ?? this.id,
    title: title ?? this.title,
    intervalMinutes: intervalMinutes ?? this.intervalMinutes,
    startAt: startAt ?? this.startAt,
    mode: mode ?? this.mode,
    exact: exact ?? this.exact,
    activeHours: activeHours ?? this.activeHours,
    windowStartMinute: windowStartMinute ?? this.windowStartMinute,
    windowEndMinute: windowEndMinute ?? this.windowEndMinute,
    active: active ?? this.active,
    endDate: clearEndDate ? null : endDate ?? this.endDate,
  );

  factory Reminder.fromJson(Map<String, dynamic> json) => Reminder(
    id: json['id'] as String? ?? '',
    title: json['title'] as String? ?? '',
    intervalMinutes: (json['intervalMinutes'] as num?)?.toInt() ?? 60,
    startAt: DateTime.fromMillisecondsSinceEpoch(
      (json['startAt'] as num?)?.toInt() ?? 0,
    ),
    mode: json['mode'] == 'alarm'
        ? ReminderMode.alarm
        : ReminderMode.notification,
    exact: json['exact'] as bool? ?? false,
    activeHours: json['activeHours'] as bool? ?? false,
    windowStartMinute: (json['windowStartMinute'] as num?)?.toInt() ?? 480,
    windowEndMinute: (json['windowEndMinute'] as num?)?.toInt() ?? 1320,
    active: json['active'] as bool? ?? true,
    endDate: parseLocalDateIdentifier(json['endDate']),
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'intervalMinutes': intervalMinutes,
    'startAt': startAt.millisecondsSinceEpoch,
    'mode': mode.name,
    'exact': exact,
    'activeHours': activeHours,
    'windowStartMinute': windowStartMinute,
    'windowEndMinute': windowEndMinute,
    'active': active,
    if (endDate != null) 'endDate': localDateIdentifier(endDate!),
  };

  String get intervalLabel => intervalText(intervalMinutes);

  DateTime? nextAt(DateTime now) {
    if (!active || intervalMinutes <= 0) return null;
    if (endDate != null && compareLocalDates(endDate!, startAt) < 0) {
      return null;
    }
    final interval = Duration(minutes: intervalMinutes);
    final nowMs = now.millisecondsSinceEpoch;
    final startMs = startAt.millisecondsSinceEpoch;
    final index = nowMs < startMs
        ? 0
        : ((nowMs - startMs) ~/ interval.inMilliseconds) + 1;
    var candidate = startAt.add(interval * index);
    if (!_withinEndDate(candidate)) return null;
    if (!activeHours) return candidate;
    final from = windowStartMinute.clamp(0, 1439);
    final until = windowEndMinute.clamp(0, 1439);
    if (from == until) return null;
    var currentIndex = index;
    for (var day = 0; day < 3660; day++) {
      if (!_withinEndDate(candidate)) return null;
      final minute = candidate.hour * 60 + candidate.minute;
      final inside = from < until
          ? minute >= from && minute < until
          : minute >= from || minute < until;
      if (inside) return candidate;
      final nextWindowIsToday = from < until
          ? minute < from
          : minute >= until && minute < from;
      final windowStart = DateTime(
        candidate.year,
        candidate.month,
        candidate.day + (nextWindowIsToday ? 0 : 1),
        from ~/ 60,
        from % 60,
      );
      final delta = windowStart.millisecondsSinceEpoch - startMs;
      final firstIndex = delta <= 0
          ? 0
          : (delta + interval.inMilliseconds - 1) ~/ interval.inMilliseconds;
      currentIndex += 1;
      if (firstIndex > currentIndex) currentIndex = firstIndex;
      candidate = startAt.add(interval * currentIndex);
    }
    return null;
  }

  bool _withinEndDate(DateTime date) =>
      endDate == null || compareLocalDates(date, endDate!) <= 0;

  bool isPastEndDate(DateTime now) =>
      endDate != null && compareLocalDates(now, endDate!) > 0;
}

String localDateIdentifier(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

DateTime? parseLocalDateIdentifier(Object? value) {
  if (value is! String) return null;
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value);
  if (match == null) return null;
  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  final parsed = DateTime(year, month, day);
  if (parsed.year != year || parsed.month != month || parsed.day != day) {
    return null;
  }
  return parsed;
}

int compareLocalDates(DateTime left, DateTime right) {
  final leftKey = left.year * 10000 + left.month * 100 + left.day;
  final rightKey = right.year * 10000 + right.month * 100 + right.day;
  return leftKey.compareTo(rightKey);
}

enum EventCycle { once, monthly, yearly }

class DateEvent {
  const DateEvent({
    required this.id,
    required this.title,
    required this.dateAt,
    required this.cycle,
    required this.allDay,
    required this.advanceMinutes,
  });

  final String id;
  final String title;
  final DateTime dateAt;
  final EventCycle cycle;
  final bool allDay;
  final int advanceMinutes;

  DateEvent copyWith({
    String? id,
    String? title,
    DateTime? dateAt,
    EventCycle? cycle,
    bool? allDay,
    int? advanceMinutes,
  }) => DateEvent(
    id: id ?? this.id,
    title: title ?? this.title,
    dateAt: dateAt ?? this.dateAt,
    cycle: cycle ?? this.cycle,
    allDay: allDay ?? this.allDay,
    advanceMinutes: advanceMinutes ?? this.advanceMinutes,
  );

  factory DateEvent.fromJson(Map<String, dynamic> json) => DateEvent(
    id: json['id'] as String? ?? '',
    title: json['title'] as String? ?? '',
    dateAt: json['wallTime'] is String
        ? DateTime.parse(json['wallTime'] as String)
        : DateTime.fromMillisecondsSinceEpoch(
            (json['dateAt'] as num?)?.toInt() ?? 0,
          ),
    cycle: EventCycle.values.firstWhere(
      (value) => value.name == json['type'],
      orElse: () => EventCycle.once,
    ),
    allDay: json['allDay'] as bool? ?? false,
    advanceMinutes: (json['advanceMinutes'] as num?)?.toInt() ?? 0,
  );

  Map<String, Object> toJson() => {
    'id': id,
    'title': title,
    'dateAt': dateAt.millisecondsSinceEpoch,
    'wallTime':
        '${dateAt.year.toString().padLeft(4, '0')}-${dateAt.month.toString().padLeft(2, '0')}-${dateAt.day.toString().padLeft(2, '0')}T${dateAt.hour.toString().padLeft(2, '0')}:${dateAt.minute.toString().padLeft(2, '0')}',
    'type': cycle.name,
    'allDay': allDay,
    'advanceMinutes': advanceMinutes,
  };

  DateTime? nextAt(DateTime now) {
    if (cycle == EventCycle.once) {
      if (allDay) {
        final date = dateAtMidnight(dateAt);
        return _sameOrAfterDay(date, now) ? date : null;
      }
      return dateAt.isAfter(now) ? dateAt : null;
    }
    final anchorDay = dateAt.day;
    for (var offset = 0; offset <= 2400; offset++) {
      final year = cycle == EventCycle.yearly
          ? now.year + offset
          : DateTime(now.year, now.month + offset, 1).year;
      final month = cycle == EventCycle.yearly
          ? dateAt.month
          : DateTime(now.year, now.month + offset, 1).month;
      if (cycle == EventCycle.yearly && year < dateAt.year) continue;
      final lastDay = DateTime(year, month + 1, 0).day;
      final date = DateTime(
        year,
        month,
        anchorDay < lastDay ? anchorDay : lastDay,
        allDay ? 0 : dateAt.hour,
        allDay ? 0 : dateAt.minute,
      );
      if (allDay ? _sameOrAfterDay(date, now) : date.isAfter(now)) return date;
    }
    return null;
  }

  String countdown(DateTime now) {
    final next = nextAt(now);
    if (next == null) return 'No upcoming occurrence';
    final days = dayDifference(dateAtMidnight(now), dateAtMidnight(next));
    if (allDay) {
      if (days == 0) return 'Today';
      if (days == 1) return 'Tomorrow';
      return '$days days left';
    }
    if (days > 0) return days == 1 ? '1 day left' : '$days days left';
    final remaining = next.difference(now);
    final minutes = remaining.inMinutes;
    if (minutes >= 60) return '${minutes ~/ 60}h ${minutes % 60}m today';
    return '${minutes.clamp(1, 59)}m today';
  }
}

String intervalText(int minutes) {
  if (minutes >= 1440 && minutes % 1440 == 0) {
    final days = minutes ~/ 1440;
    return 'every $days ${days == 1 ? 'day' : 'days'}';
  }
  if (minutes >= 60 && minutes % 60 == 0) {
    final hours = minutes ~/ 60;
    return 'every $hours ${hours == 1 ? 'hour' : 'hours'}';
  }
  return 'every $minutes ${minutes == 1 ? 'minute' : 'minutes'}';
}

String formatClock(DateTime date) {
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  return '$hour:$minute ${date.hour < 12 ? 'AM' : 'PM'}';
}

String formatDate(DateTime date, {bool withWeekday = true}) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  final day = '${months[date.month - 1]} ${date.day}';
  return withWeekday ? '${weekdays[date.weekday - 1]}, $day' : day;
}

DateTime dateAtMidnight(DateTime date) =>
    DateTime(date.year, date.month, date.day);

bool _sameOrAfterDay(DateTime date, DateTime now) =>
    !dateAtMidnight(date).isBefore(dateAtMidnight(now));

int dayDifference(DateTime from, DateTime to) {
  var cursor = dateAtMidnight(from);
  final end = dateAtMidnight(to);
  var days = 0;
  while (cursor.isBefore(end) && days < 100000) {
    cursor = cursor.add(const Duration(days: 1));
    days++;
  }
  return days;
}
