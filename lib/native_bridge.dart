import 'dart:convert';

import 'package:flutter/services.dart';

class NativeBridge {
  NativeBridge._();

  static const _channel = MethodChannel('dev.giann.remind_me/native');

  static Future<Map<String, dynamic>> permissions() async {
    try {
      return Map<String, dynamic>.from(
        await _channel.invokeMethod<Map<dynamic, dynamic>>('permissions') ??
            const {},
      );
    } on PlatformException {
      return {
        'notifications': false,
        'runtimeNotifications': false,
        'notificationsPrompted': false,
        'notificationsCanAskAgain': false,
        'notificationsNeedSettings': true,
        'exactAlarms': false,
        'notificationChannels': const <String, dynamic>{},
      };
    }
  }

  static Future<bool> setupComplete() async {
    try {
      return await _channel.invokeMethod<bool>('setupComplete') ?? false;
    } on PlatformException {
      return false;
    }
  }

  static Future<bool> completeSetup() async {
    try {
      return await _channel.invokeMethod<bool>('completeSetup') ?? false;
    } on PlatformException {
      return false;
    }
  }

  static Future<String> loadSchedule() async {
    try {
      return await _channel.invokeMethod<String>('loadSchedule') ??
          '{"version":1,"reminders":[],"events":[]}';
    } on PlatformException {
      return '{"version":1,"reminders":[],"events":[]}';
    }
  }

  static Future<Map<String, dynamic>> saveSchedule(
    Map<String, Object?> schedule,
  ) async {
    final raw = jsonEncode(schedule);
    try {
      return Map<String, dynamic>.from(
        await _channel.invokeMethod<Map<dynamic, dynamic>>('saveSchedule', {
              'json': raw,
            }) ??
            const {},
      );
    } on PlatformException catch (error) {
      return {
        'ok': false,
        'error': error.message ?? 'Could not save the schedule.',
      };
    }
  }

  static Future<Map<String, dynamic>> requestNotifications() async {
    try {
      return Map<String, dynamic>.from(
        await _channel.invokeMethod<Map<dynamic, dynamic>>(
              'requestNotifications',
            ) ??
            const {},
      );
    } on PlatformException {
      return {
        'notifications': false,
        'notificationsCanAskAgain': false,
        'notificationsNeedSettings': true,
      };
    }
  }

  static Future<void> openAlarmSettings() async {
    try {
      await _channel.invokeMethod<bool>('openAlarmSettings');
    } on PlatformException {
      // Android may refuse to open the settings screen.
    }
  }

  static Future<void> openExactAlarmSettings() async {
    try {
      await _channel.invokeMethod<bool>('openExactAlarmSettings');
    } on PlatformException {
      // Android can refuse the settings activity on some vendor builds.
    }
  }

  static Future<void> openNotificationSettings() async {
    try {
      await _channel.invokeMethod<bool>('openNotificationSettings');
    } on PlatformException {
      // Settings may not expose a direct app notification page on older Android versions.
    }
  }

  static Future<bool> openNotificationChannelSettings(String channel) async {
    try {
      return await _channel.invokeMethod<bool>(
            'openNotificationChannelSettings',
            {'channel': channel},
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  static Future<List<Map<String, String>>> activeAlarms() async {
    try {
      final values =
          await _channel.invokeMethod<List<dynamic>>('activeAlarms') ??
          const [];
      return values
          .map((value) => Map<String, String>.from(value as Map))
          .toList(growable: false);
    } on PlatformException {
      return const [];
    }
  }

  static Future<void> stopAlarm(String id) async {
    try {
      await _channel.invokeMethod<bool>('stopAlarm', {'id': id});
    } on PlatformException {
      // A native alarm may have ended while the app resumed.
    }
  }

  static Future<bool> snoozeAlarm(String id) async {
    try {
      return await _channel.invokeMethod<bool>('snoozeAlarm', {'id': id}) ??
          false;
    } on PlatformException {
      return false;
    }
  }
}
