enum WaterLevelStatus {
  full,
  empty,
}

enum DeviceConnectivity {
  online,
  offline,
  sleeping,
}

enum LogLevel {
  danger,
  warning,
  safe,
}

class DeviceLogItem {
  const DeviceLogItem({
    required this.id,
    required this.level,
    required this.message,
    required this.timeLabel,
  });

  final String id;
  final LogLevel level;
  final String message;
  final String timeLabel;
}

class FeedScheduleItem {
  const FeedScheduleItem({
    required this.id,
    required this.timeLabel,
    required this.enabled,
    this.portions = 1,
  });

  final String id;
  final String timeLabel;
  final bool enabled;
  final int portions;

  FeedScheduleItem copyWith({
    String? timeLabel,
    bool? enabled,
    int? portions,
  }) {
    return FeedScheduleItem(
      id: id,
      timeLabel: timeLabel ?? this.timeLabel,
      enabled: enabled ?? this.enabled,
      portions: portions ?? this.portions,
    );
  }
}

class SensorThresholds {
  const SensorThresholds({
    required this.tempWarningC,
    required this.tempDangerC,
    required this.turbidityWarning,
    required this.turbidityDanger,
  });

  final double tempWarningC;
  final double tempDangerC;
  final String turbidityWarning;
  final String turbidityDanger;
}

class SensorReadingPoint {
  const SensorReadingPoint({
    required this.label,
    required this.temperatureC,
    required this.turbidityIndex,
  });

  final String label;
  final double temperatureC;
  // Nilai relatif kekeruhan (0 = jernih, 100 = sangat keruh), bukan NTU.
  final double turbidityIndex;
}

class AquaponicsDevice {
  const AquaponicsDevice({
    required this.id,
    required this.name,
    required this.connectivity,
    required this.statusTimeLabel,
    required this.temperatureC,
    required this.turbidityLabel,
    required this.waterLevel,
    required this.pumpOn,
    required this.filterCleaning,
    required this.lastFeedLabel,
    required this.schedules,
    required this.thresholds,
    required this.history24h,
    required this.history7d,
    required this.logs,
  });

  final String id;
  final String name;
  final DeviceConnectivity connectivity;
  final String statusTimeLabel;
  final double temperatureC;
  final String turbidityLabel;
  final WaterLevelStatus waterLevel;
  final bool pumpOn;
  final bool filterCleaning;
  final String lastFeedLabel;
  final List<FeedScheduleItem> schedules;
  final SensorThresholds thresholds;
  final List<SensorReadingPoint> history24h;
  final List<SensorReadingPoint> history7d;
  final List<DeviceLogItem> logs;

  bool get isOffline => connectivity == DeviceConnectivity.offline;
  bool get isSleeping => connectivity == DeviceConnectivity.sleeping;
  bool get isWaterEmpty => waterLevel == WaterLevelStatus.empty;

  bool get hasDanger =>
      isWaterEmpty || logs.any((log) => log.level == LogLevel.danger);

  bool get hasProblem => isWaterEmpty || isOffline || hasDanger;

  int get sortPriority {
    if (isWaterEmpty) return 0;
    if (isOffline) return 1;
    if (hasDanger) return 2;
    return 3;
  }

  AquaponicsDevice copyWith({
    String? name,
    DeviceConnectivity? connectivity,
    String? statusTimeLabel,
    double? temperatureC,
    String? turbidityLabel,
    WaterLevelStatus? waterLevel,
    bool? pumpOn,
    bool? filterCleaning,
    String? lastFeedLabel,
    List<FeedScheduleItem>? schedules,
    SensorThresholds? thresholds,
    List<SensorReadingPoint>? history24h,
    List<SensorReadingPoint>? history7d,
    List<DeviceLogItem>? logs,
  }) {
    return AquaponicsDevice(
      id: id,
      name: name ?? this.name,
      connectivity: connectivity ?? this.connectivity,
      statusTimeLabel: statusTimeLabel ?? this.statusTimeLabel,
      temperatureC: temperatureC ?? this.temperatureC,
      turbidityLabel: turbidityLabel ?? this.turbidityLabel,
      waterLevel: waterLevel ?? this.waterLevel,
      pumpOn: pumpOn ?? this.pumpOn,
      filterCleaning: filterCleaning ?? this.filterCleaning,
      lastFeedLabel: lastFeedLabel ?? this.lastFeedLabel,
      schedules: schedules ?? this.schedules,
      thresholds: thresholds ?? this.thresholds,
      history24h: history24h ?? this.history24h,
      history7d: history7d ?? this.history7d,
      logs: logs ?? this.logs,
    );
  }
}
