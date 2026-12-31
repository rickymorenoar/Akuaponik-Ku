import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/notifications/notification_service.dart';
import '../data/debug_mock_devices.dart';
import '../data/device_models.dart';

enum DevicesViewMode {
  normal,
  loading,
  empty,
  error,
}

class ActionFeedback {
  const ActionFeedback({
    required this.id,
    required this.message,
    this.isError = false,
  });

  final int id;
  final String message;
  final bool isError;
}

class DevicesState {
  const DevicesState({
    required this.devices,
    required this.viewMode,
    this.errorMessage,
    this.waitingActions = const {},
    this.feedback,
  });

  final List<AquaponicsDevice> devices;
  final DevicesViewMode viewMode;
  final String? errorMessage;
  // Key contoh: 'feed:alat-1', 'pump:alat-1', 'filter:alat-1'
  final Set<String> waitingActions;
  final ActionFeedback? feedback;

  bool isWaiting(String actionKey) => waitingActions.contains(actionKey);

  List<AquaponicsDevice> get sortedDevices {
    final copy = [...devices];
    copy.sort((a, b) => a.sortPriority.compareTo(b.sortPriority));
    return copy;
  }

  AquaponicsDevice? findById(String id) {
    for (final device in devices) {
      if (device.id == id) return device;
    }
    return null;
  }

  DevicesState copyWith({
    List<AquaponicsDevice>? devices,
    DevicesViewMode? viewMode,
    String? errorMessage,
    Set<String>? waitingActions,
    ActionFeedback? feedback,
    bool clearFeedback = false,
  }) {
    return DevicesState(
      devices: devices ?? this.devices,
      viewMode: viewMode ?? this.viewMode,
      errorMessage: errorMessage,
      waitingActions: waitingActions ?? this.waitingActions,
      feedback: clearFeedback ? null : (feedback ?? this.feedback),
    );
  }
}

class DevicesNotifier extends Notifier<DevicesState> {
  final List<Timer> _timers = [];
  Timer? _feedbackTimer;
  int _feedbackCounter = 0;

  @override
  DevicesState build() {
    ref.onDispose(() {
      for (final timer in _timers) {
        timer.cancel();
      }
      _timers.clear();
      _feedbackTimer?.cancel();
    });

    final initialDevices = buildDebugMockDevices();
    return DevicesState(
      devices: initialDevices,
      viewMode: initialDevices.isEmpty
          ? DevicesViewMode.empty
          : DevicesViewMode.normal,
    );
  }

  void setDebugViewMode(DevicesViewMode mode) {
    if (!kDebugMode) return;
    if (mode == DevicesViewMode.empty) {
      state = state.copyWith(viewMode: mode, devices: const []);
      return;
    }
    if (mode == DevicesViewMode.error) {
      state = state.copyWith(
        viewMode: mode,
        errorMessage: 'Tidak dapat memuat daftar alat. Periksa koneksi.',
      );
      return;
    }
    final devices = state.devices.isEmpty
        ? buildDebugMockDevices()
        : state.devices;
    state = state.copyWith(viewMode: mode, devices: devices);
  }

  Future<void> refresh() async {
    state = state.copyWith(viewMode: DevicesViewMode.loading);
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final devices = buildDebugMockDevices();
    state = state.copyWith(
      devices: devices,
      viewMode: devices.isEmpty ? DevicesViewMode.empty : DevicesViewMode.normal,
    );
  }

  void triggerFeed(String deviceId) {
    final device = state.findById(deviceId);
    final actionKey = 'feed:$deviceId';
    if (device == null ||
        device.isOffline ||
        device.isSleeping ||
        state.isWaiting(actionKey) ||
        !kDebugMode) {
      return;
    }

    _setWaiting(actionKey, true);
    final timer = Timer(const Duration(milliseconds: 900), () {
      _setWaiting(actionKey, false);
      final current = state.findById(deviceId);
      if (current == null) return;
      final updatedLogs = [
        DeviceLogItem(
          id: 'log-feed-${DateTime.now().millisecondsSinceEpoch}',
          level: LogLevel.safe,
          message: 'Ikan sudah diberi makan.',
          timeLabel: 'Baru saja',
        ),
        ...current.logs,
      ];
      _updateDevice(
        current.copyWith(
          lastFeedLabel: 'Baru saja',
          logs: updatedLogs,
        ),
      );
      _showFeedback('Ikan sudah diberi makan.');
    });
    _timers.add(timer);
  }

  void togglePump(String deviceId) {
    final device = state.findById(deviceId);
    final actionKey = 'pump:$deviceId';
    if (device == null ||
        device.isOffline ||
        device.isSleeping ||
        state.isWaiting(actionKey) ||
        (device.isWaterEmpty && !device.pumpOn) ||
        !kDebugMode) {
      return;
    }

    final nextPumpOn = !device.pumpOn;
    _setWaiting(actionKey, true);
    final timer = Timer(const Duration(milliseconds: 700), () {
      _setWaiting(actionKey, false);
      final current = state.findById(deviceId);
      if (current == null) return;
      _updateDevice(current.copyWith(pumpOn: nextPumpOn));
      _showFeedback(nextPumpOn ? 'Pompa dinyalakan.' : 'Pompa dimatikan.');
    });
    _timers.add(timer);
  }

  void triggerCleanFilter(String deviceId) {
    final device = state.findById(deviceId);
    final actionKey = 'filter:$deviceId';
    if (device == null ||
        device.isOffline ||
        device.isSleeping ||
        device.filterCleaning ||
        state.isWaiting(actionKey) ||
        !kDebugMode) {
      return;
    }

    _updateDevice(device.copyWith(filterCleaning: true));
    _setWaiting(actionKey, true);

    final timer = Timer(const Duration(milliseconds: 1100), () {
      _setWaiting(actionKey, false);
      final current = state.findById(deviceId);
      if (current == null) return;
      final updatedLogs = [
        DeviceLogItem(
          id: 'log-clean-${DateTime.now().millisecondsSinceEpoch}',
          level: LogLevel.safe,
          message: 'Pembersihan saringan selesai.',
          timeLabel: 'Baru saja',
        ),
        ...current.logs,
      ];
      _updateDevice(
        current.copyWith(filterCleaning: false, logs: updatedLogs),
      );
      _showFeedback('Saringan selesai dibersihkan.');
    });
    _timers.add(timer);
  }

  Future<void> deleteDevice(String deviceId) async {
    final device = state.findById(deviceId);
    if (device == null || !kDebugMode) return;

    final scheduleIds = [for (final s in device.schedules) s.id];
    final nextList = [
      for (final d in state.devices)
        if (d.id != deviceId) d,
    ];
    state = state.copyWith(
      devices: nextList,
      viewMode:
          nextList.isEmpty ? DevicesViewMode.empty : DevicesViewMode.normal,
    );

    try {
      await ref.read(notificationServiceProvider).cancelDeviceNotifications(
            deviceId: deviceId,
            scheduleIds: scheduleIds,
          );
    } catch (_) {
      // Abaikan jika plugin notifikasi tidak aktif di test.
    }
    _showFeedback('${device.name} dihapus.');
  }

  Future<String?> addSchedule({
    required String deviceId,
    required int hour,
    required int minute,
    required int portions,
  }) async {
    final device = state.findById(deviceId);
    if (device == null || !kDebugMode) return null;

    final timeLabel =
        '${hour.toString().padLeft(2, '0')}.${minute.toString().padLeft(2, '0')}';

    final duplicate = device.schedules.any((s) => s.timeLabel == timeLabel);
    if (duplicate) {
      return 'Jadwal pukul $timeLabel sudah ada.';
    }

    final newSchedule = FeedScheduleItem(
      id: 'sch-${DateTime.now().millisecondsSinceEpoch}',
      timeLabel: timeLabel,
      enabled: true,
      portions: portions,
    );

    final nextSchedules = [...device.schedules, newSchedule]
      ..sort((a, b) => a.timeLabel.compareTo(b.timeLabel));
    _updateDevice(device.copyWith(schedules: nextSchedules));

    try {
      await ref.read(notificationServiceProvider).scheduleDailyFeedNotification(
            deviceId: device.id,
            deviceName: device.name,
            scheduleId: newSchedule.id,
            hour: hour,
            minute: minute,
          );
    } catch (_) {
      // Abaikan jika plugin notifikasi tidak aktif di test.
    }
    _showFeedback('Jadwal pukul $timeLabel ditambahkan.');
    return null;
  }

  Future<void> deleteSchedule({
    required String deviceId,
    required String scheduleId,
  }) async {
    final device = state.findById(deviceId);
    if (device == null || !kDebugMode) return;

    final nextSchedules = [
      for (final s in device.schedules)
        if (s.id != scheduleId) s,
    ];
    _updateDevice(device.copyWith(schedules: nextSchedules));

    try {
      await ref.read(notificationServiceProvider).cancelFeedNotification(
            deviceId: deviceId,
            scheduleId: scheduleId,
          );
    } catch (_) {
      // Abaikan jika plugin notifikasi tidak aktif di test.
    }
    _showFeedback('Jadwal pakan dihapus.');
  }

  Future<void> toggleSchedule(String deviceId, String scheduleId) async {
    final device = state.findById(deviceId);
    if (device == null || !kDebugMode) return;

    FeedScheduleItem? toggled;
    final nextSchedules = [
      for (final s in device.schedules)
        if (s.id == scheduleId) (toggled = s.copyWith(enabled: !s.enabled)) else s,
    ];
    _updateDevice(device.copyWith(schedules: nextSchedules));

    if (toggled != null) {
      try {
        final notif = ref.read(notificationServiceProvider);
        if (toggled.enabled) {
          final parts = toggled.timeLabel.split('.');
          final hour = int.tryParse(parts[0]) ?? 7;
          final minute = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
          await notif.scheduleDailyFeedNotification(
            deviceId: device.id,
            deviceName: device.name,
            scheduleId: toggled.id,
            hour: hour,
            minute: minute,
          );
        } else {
          await notif.cancelFeedNotification(
            deviceId: device.id,
            scheduleId: toggled.id,
          );
        }
      } catch (_) {
        // Abaikan jika plugin notifikasi tidak aktif di test.
      }
    }
  }

  void _updateDevice(AquaponicsDevice updated) {
    final nextList = [
      for (final d in state.devices)
        if (d.id == updated.id) updated else d,
    ];
    state = state.copyWith(devices: nextList);
  }

  void _setWaiting(String actionKey, bool waiting) {
    final next = Set<String>.from(state.waitingActions);
    if (waiting) {
      next.add(actionKey);
    } else {
      next.remove(actionKey);
    }
    state = state.copyWith(waitingActions: next);
  }

  void _showFeedback(String message) {
    _feedbackTimer?.cancel();
    _feedbackCounter++;
    state = state.copyWith(
      feedback: ActionFeedback(id: _feedbackCounter, message: message),
    );
    _feedbackTimer = Timer(const Duration(seconds: 3), () {
      state = state.copyWith(clearFeedback: true);
    });
  }
}

final devicesProvider = NotifierProvider<DevicesNotifier, DevicesState>(
  DevicesNotifier.new,
);
