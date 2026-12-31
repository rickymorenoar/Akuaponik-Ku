import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';

import '../../features/devices/data/debug_mock_devices.dart';
import 'notification_service.dart';

const String _hourlyProblemTaskName = 'hourlyProblemSummaryCheck';
const String _hourlyProblemUniqueName = 'akuaponik_ku_hourly_problem_check';

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    if (taskName == _hourlyProblemTaskName) {
      // Sumber log adalah API; sebelum API ada, gunakan data tiruan di debug.
      if (kDebugMode) {
        final devices = buildDebugMockDevices();
        await LocalNotificationService.instance.showProblemSummaryIfNeeded(
          devices,
        );
      }
    }
    return true;
  });
}

Future<void> registerHourlyProblemCheck() async {
  try {
    await Workmanager().initialize(callbackDispatcher);
    await Workmanager().registerPeriodicTask(
      _hourlyProblemUniqueName,
      _hourlyProblemTaskName,
      frequency: const Duration(minutes: 30),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
    );
  } catch (_) {
    // Abaikan jika Workmanager tidak tersedia (misalnya saat widget test).
  }
}
