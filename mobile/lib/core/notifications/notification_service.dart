import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../features/devices/data/device_models.dart';

abstract class NotificationService {
  Future<void> initialize({
    void Function(String? payload)? onSelectNotification,
  });
  Future<String?> getLaunchPayload();
  Future<bool> requestPermission();
  Future<bool> areNotificationsEnabled();
  Future<void> scheduleDailyFeedNotification({
    required String deviceId,
    required String deviceName,
    required String scheduleId,
    required int hour,
    required int minute,
  });
  Future<void> cancelFeedNotification({
    required String deviceId,
    required String scheduleId,
  });
  Future<void> cancelDeviceNotifications({
    required String deviceId,
    required List<String> scheduleIds,
  });
  Future<void> showProblemSummaryIfNeeded(List<AquaponicsDevice> devices);
}

class LocalNotificationService implements NotificationService {
  LocalNotificationService._();

  static final LocalNotificationService instance = LocalNotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const _feedChannelId = 'feed_reminders';
  static const _feedChannelName = 'Pengingat Jadwal Pakan';
  static const _summaryChannelId = 'problem_summary';
  static const _summaryChannelName = 'Ringkasan Masalah Alat';
  static const int _summaryNotificationId = 99001;

  @override
  Future<void> initialize({
    void Function(String? payload)? onSelectNotification,
  }) async {
    if (_initialized) return;

    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: androidSettings);

    await _plugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (response) {
        onSelectNotification?.call(response.payload);
      },
    );
    _initialized = true;
  }

  @override
  Future<String?> getLaunchPayload() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details != null && details.didNotificationLaunchApp) {
      return details.notificationResponse?.payload;
    }
    return null;
  }

  @override
  Future<bool> requestPermission() async {
    await initialize();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return false;
    final granted = await android.requestNotificationsPermission();
    return granted ?? false;
  }

  @override
  Future<bool> areNotificationsEnabled() async {
    await initialize();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return false;
    final enabled = await android.areNotificationsEnabled();
    return enabled ?? false;
  }

  @override
  Future<void> scheduleDailyFeedNotification({
    required String deviceId,
    required String deviceName,
    required String scheduleId,
    required int hour,
    required int minute,
  }) async {
    await initialize();
    final id = _feedNotificationId(deviceId, scheduleId);
    final scheduledDate = _nextWibTime(hour, minute);
    final hh = hour.toString().padLeft(2, '0');
    final mm = minute.toString().padLeft(2, '0');

    await _plugin.zonedSchedule(
      id: id,
      title: 'Jadwal pakan $deviceName',
      body: 'Pukul $hh.$mm. Cek pemberi pakan.',
      scheduledDate: scheduledDate,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _feedChannelId,
          _feedChannelName,
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
      payload: 'route:/alat/$deviceId/kontrol',
    );
  }

  @override
  Future<void> cancelFeedNotification({
    required String deviceId,
    required String scheduleId,
  }) async {
    await initialize();
    await _plugin.cancel(id: _feedNotificationId(deviceId, scheduleId));
  }

  @override
  Future<void> cancelDeviceNotifications({
    required String deviceId,
    required List<String> scheduleIds,
  }) async {
    await initialize();
    for (final scheduleId in scheduleIds) {
      await _plugin.cancel(id: _feedNotificationId(deviceId, scheduleId));
    }
  }

  @override
  Future<void> showProblemSummaryIfNeeded(
    List<AquaponicsDevice> devices,
  ) async {
    final summary = buildProblemSummaryMessage(devices);
    if (summary == null) return;

    await initialize();
    await _plugin.show(
      id: _summaryNotificationId,
      title: 'Perlu dicek',
      body: summary,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _summaryChannelId,
          _summaryChannelName,
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      payload: 'route:/log',
    );
  }

  static String? buildProblemSummaryMessage(List<AquaponicsDevice> devices) {
    final problemLogs = <({String deviceName, DeviceLogItem log})>[];
    for (final device in devices) {
      if (!device.hasProblem) continue;
      for (final log in device.logs) {
        if (log.level == LogLevel.danger || log.level == LogLevel.warning) {
          problemLogs.add((deviceName: device.name, log: log));
          break;
        }
      }
    }

    if (problemLogs.isEmpty) return null;

    final first = problemLogs.first;
    final shortIssue = first.log.message.split('.').first.toLowerCase();
    if (problemLogs.length == 1) {
      return '${first.deviceName}: $shortIssue.';
    }
    return '${first.deviceName}: $shortIssue (${problemLogs.length} masalah).';
  }

  int _feedNotificationId(String deviceId, String scheduleId) {
    return Object.hash(deviceId, scheduleId) & 0x7FFFFFFF;
  }

  tz.TZDateTime _nextWibTime(int hour, int minute) {
    final wib = tz.getLocation('Asia/Jakarta');
    final now = tz.TZDateTime.now(wib);
    var scheduled = tz.TZDateTime(wib, now.year, now.month, now.day, hour, minute);
    if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }
}

final notificationServiceProvider = Provider<NotificationService>(
  (ref) => LocalNotificationService.instance,
);

/// Memeriksa status izin notifikasi di UI agar menu Kontrol dapat menampilkan
/// tombol aktifkan kembali jika izin sebelumnya ditolak.
class NotificationPermissionNotifier extends Notifier<bool> {
  @override
  bool build() {
    if (!kIsWeb) {
      Future.microtask(_syncStatus);
    }
    return true;
  }

  Future<void> _syncStatus() async {
    try {
      final enabled =
          await ref.read(notificationServiceProvider).areNotificationsEnabled();
      state = enabled;
    } catch (_) {
      // Abaikan di lingkungan test tanpa platform channel.
    }
  }

  Future<bool> request() async {
    try {
      final granted =
          await ref.read(notificationServiceProvider).requestPermission();
      state = granted;
      return granted;
    } catch (_) {
      return false;
    }
  }

  void setDeclined() {
    state = false;
  }
}

final notificationPermissionProvider =
    NotifierProvider<NotificationPermissionNotifier, bool>(
  NotificationPermissionNotifier.new,
);
