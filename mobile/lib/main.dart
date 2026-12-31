import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'core/notifications/background_tasks.dart';
import 'core/notifications/notification_service.dart';
import 'core/router/app_router.dart';
import 'features/intro/data/intro_storage.dart';
import 'features/intro/ui/intro_screen.dart';
import 'theme/app_theme.dart';

final _rootRouter = createAppRouter();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await LocalNotificationService.instance.initialize(
    onSelectNotification: (payload) {
      if (payload != null && payload.startsWith('route:')) {
        final target = payload.substring('route:'.length);
        _rootRouter.go(target);
      }
    },
  );
  final launchPayload =
      await LocalNotificationService.instance.getLaunchPayload();
  final initialRouteFromNotif =
      (launchPayload != null && launchPayload.startsWith('route:'))
          ? launchPayload.substring('route:'.length)
          : null;
  await registerHourlyProblemCheck();

  runApp(
    ProviderScope(
      overrides: [
        if (initialRouteFromNotif != null)
          pendingNotificationRouteProvider.overrideWithBuild(
            (ref, notifier) => initialRouteFromNotif,
          ),
      ],
      child: AkuaponikApp(router: _rootRouter),
    ),
  );
}

class AkuaponikApp extends ConsumerStatefulWidget {
  const AkuaponikApp({super.key, this.router});

  final GoRouter? router;

  @override
  ConsumerState<AkuaponikApp> createState() => _AkuaponikAppState();
}

class _AkuaponikAppState extends ConsumerState<AkuaponikApp> {
  late final GoRouter _router = widget.router ?? createAppRouter();
  bool _introDone = false;

  Future<void> _prepareTargetRoute() async {
    final storage = ref.read(introStorageProvider);
    final notifPromptSeen = await storage.hasSeenNotificationPrompt();
    if (!notifPromptSeen) {
      _router.go('/izin-notifikasi');
      return;
    }

    final pendingRoute = ref.read(pendingNotificationRouteProvider);
    if (pendingRoute != null) {
      ref.read(pendingNotificationRouteProvider.notifier).setRoute(null);
      _router.go(pendingRoute);
      return;
    }

    _router.go('/');
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Akuaponik Ku',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      routerConfig: _router,
      builder: (context, child) {
        return Stack(
          fit: StackFit.expand,
          children: [
            ?child,
            if (!_introDone)
              IntroOverlay(
                onBeforeRecede: _prepareTargetRoute,
                onFinished: () {
                  if (mounted) {
                    setState(() => _introDone = true);
                  }
                },
              ),
          ],
        );
      },
    );
  }
}
