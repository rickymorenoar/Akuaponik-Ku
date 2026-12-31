import 'package:flutter/foundation.dart';

import 'device_models.dart';

/// Data tiruan hanya tersedia di mode debug.
/// Pada build release, daftar ini selalu kosong.
List<AquaponicsDevice> buildDebugMockDevices() {
  if (!kDebugMode) {
    return const [];
  }

  const defaultThresholds = SensorThresholds(
    tempWarningC: 30.0,
    tempDangerC: 32.0,
    turbidityWarning: 'Agak keruh',
    turbidityDanger: 'Keruh',
  );

  const defaultSchedules = [
    FeedScheduleItem(id: 'sch-1', timeLabel: '07.00', enabled: true),
    FeedScheduleItem(id: 'sch-2', timeLabel: '17.00', enabled: true),
  ];

  const sample24h = [
    SensorReadingPoint(label: '00.00', temperatureC: 26.2, turbidityIndex: 18),
    SensorReadingPoint(label: '04.00', temperatureC: 25.8, turbidityIndex: 19),
    SensorReadingPoint(label: '08.00', temperatureC: 26.6, turbidityIndex: 22),
    SensorReadingPoint(label: '12.00', temperatureC: 28.1, turbidityIndex: 25),
    SensorReadingPoint(label: '16.00', temperatureC: 28.4, turbidityIndex: 24),
    SensorReadingPoint(label: '20.00', temperatureC: 27.4, turbidityIndex: 20),
  ];

  const sample7d = [
    SensorReadingPoint(label: 'Sen', temperatureC: 27.1, turbidityIndex: 20),
    SensorReadingPoint(label: 'Sel', temperatureC: 27.5, turbidityIndex: 24),
    SensorReadingPoint(label: 'Rab', temperatureC: 28.0, turbidityIndex: 31),
    SensorReadingPoint(label: 'Kam', temperatureC: 27.2, turbidityIndex: 22),
    SensorReadingPoint(label: 'Jum', temperatureC: 26.9, turbidityIndex: 19),
    SensorReadingPoint(label: 'Sab', temperatureC: 27.6, turbidityIndex: 21),
    SensorReadingPoint(label: 'Min', temperatureC: 27.4, turbidityIndex: 20),
  ];

  return const [
    AquaponicsDevice(
      id: 'alat-1',
      name: 'Kolam Teras',
      connectivity: DeviceConnectivity.online,
      statusTimeLabel: 'Diperbarui 1 menit lalu',
      temperatureC: 27.4,
      turbidityLabel: 'Jernih',
      waterLevel: WaterLevelStatus.full,
      pumpOn: true,
      filterCleaning: false,
      lastFeedLabel: 'Hari ini, 07.00',
      schedules: defaultSchedules,
      thresholds: defaultThresholds,
      history24h: sample24h,
      history7d: sample7d,
      logs: [
        DeviceLogItem(
          id: 'log-101',
          level: LogLevel.safe,
          message: 'Ikan sudah diberi makan sesuai jadwal pagi.',
          timeLabel: '07.00',
        ),
        DeviceLogItem(
          id: 'log-102',
          level: LogLevel.safe,
          message: 'Pembersihan saringan selesai.',
          timeLabel: 'Kemarin, 18.15',
        ),
      ],
    ),
    AquaponicsDevice(
      id: 'alat-2',
      name: 'Galon Samping',
      connectivity: DeviceConnectivity.online,
      statusTimeLabel: 'Baru saja',
      temperatureC: 28.9,
      turbidityLabel: 'Agak keruh',
      waterLevel: WaterLevelStatus.empty,
      pumpOn: false,
      filterCleaning: false,
      lastFeedLabel: 'Hari ini, 07.00',
      schedules: defaultSchedules,
      thresholds: defaultThresholds,
      history24h: [
        SensorReadingPoint(label: '00.00', temperatureC: 27.0, turbidityIndex: 30),
        SensorReadingPoint(label: '04.00', temperatureC: 26.8, turbidityIndex: 34),
        SensorReadingPoint(label: '08.00', temperatureC: 27.9, turbidityIndex: 42),
        SensorReadingPoint(label: '12.00', temperatureC: 29.2, turbidityIndex: 55),
        SensorReadingPoint(label: '16.00', temperatureC: 29.0, turbidityIndex: 52),
        SensorReadingPoint(label: '20.00', temperatureC: 28.9, turbidityIndex: 48),
      ],
      history7d: sample7d,
      logs: [
        DeviceLogItem(
          id: 'log-201',
          level: LogLevel.danger,
          message: 'Air habis. Pompa dimatikan, cek kolam.',
          timeLabel: '09.52',
        ),
        DeviceLogItem(
          id: 'log-202',
          level: LogLevel.warning,
          message: 'Air mulai keruh, saringan perlu dicek.',
          timeLabel: '09.10',
        ),
        DeviceLogItem(
          id: 'log-203',
          level: LogLevel.safe,
          message: 'Ikan sudah diberi makan.',
          timeLabel: '07.00',
        ),
      ],
    ),
    AquaponicsDevice(
      id: 'alat-3',
      name: 'Kolam Belakang',
      connectivity: DeviceConnectivity.offline,
      statusTimeLabel: 'Alat tidak tersambung sejak 09.40.',
      temperatureC: 26.8,
      turbidityLabel: 'Jernih',
      waterLevel: WaterLevelStatus.full,
      pumpOn: false,
      filterCleaning: false,
      lastFeedLabel: 'Kemarin, 17.00',
      schedules: defaultSchedules,
      thresholds: defaultThresholds,
      history24h: sample24h,
      history7d: sample7d,
      logs: [
        DeviceLogItem(
          id: 'log-301',
          level: LogLevel.warning,
          message: 'Alat tidak tersambung sejak 09.40.',
          timeLabel: '09.40',
        ),
        DeviceLogItem(
          id: 'log-302',
          level: LogLevel.safe,
          message: 'Alat kembali terhubung ke jaringan.',
          timeLabel: 'Kemarin, 19.05',
        ),
      ],
    ),
  ];
}
