import 'package:go_router/go_router.dart';

import '../../features/dashboard/ui/dashboard_screen.dart';
import '../../features/dashboard/ui/home_dashboard_screen.dart';
import '../../features/devices/ui/device_shell_screen.dart';
import '../../features/devices/ui/devices_screen.dart';
import '../../features/feeding/ui/control_screen.dart';
import '../../features/guide/ui/guide_screen.dart';
import '../../features/history/ui/history_screen.dart';
import '../../features/logs/ui/all_logs_screen.dart';
import '../../features/logs/ui/logs_screen.dart';
import '../../features/notifications/ui/notification_permission_screen.dart';
import 'main_shell_screen.dart';

GoRouter createAppRouter() => GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/izin-notifikasi',
      builder: (context, state) => const NotificationPermissionScreen(),
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return MainShellScreen(navigationShell: navigationShell);
      },
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => const HomeDashboardScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/alat',
              builder: (context, state) => const DevicesScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/log',
              builder: (context, state) => const AllLogsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/panduan',
              builder: (context, state) => const GuideScreen(),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/alat/:deviceId',
      redirect: (context, state) {
        final deviceId = state.pathParameters['deviceId'] ?? '';
        if (state.uri.path == '/alat/$deviceId') {
          return '/alat/$deviceId/beranda';
        }
        return null;
      },
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) {
            final deviceId = state.pathParameters['deviceId'] ?? '';
            return DeviceShellScreen(
              deviceId: deviceId,
              navigationShell: navigationShell,
            );
          },
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: 'beranda',
                  builder: (context, state) {
                    final deviceId = state.pathParameters['deviceId'] ?? '';
                    return DashboardScreen(deviceId: deviceId);
                  },
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: 'kontrol',
                  builder: (context, state) {
                    final deviceId = state.pathParameters['deviceId'] ?? '';
                    return ControlScreen(deviceId: deviceId);
                  },
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: 'grafik',
                  builder: (context, state) {
                    final deviceId = state.pathParameters['deviceId'] ?? '';
                    return HistoryScreen(deviceId: deviceId);
                  },
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: 'log',
                  builder: (context, state) {
                    final deviceId = state.pathParameters['deviceId'] ?? '';
                    return LogsScreen(deviceId: deviceId);
                  },
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  ],
);
