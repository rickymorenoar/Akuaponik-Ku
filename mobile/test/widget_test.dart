import 'package:akuaponik_app/core/notifications/notification_service.dart';
import 'package:akuaponik_app/features/devices/data/debug_mock_devices.dart';
import 'package:akuaponik_app/features/devices/data/device_models.dart';
import 'package:akuaponik_app/features/devices/providers/devices_provider.dart';
import 'package:akuaponik_app/features/intro/ui/intro_screen.dart';
import 'package:akuaponik_app/features/intro/data/intro_storage.dart';
import 'package:akuaponik_app/main.dart';
import 'package:akuaponik_app/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeIntroStorage implements IntroStorage {
  _FakeIntroStorage({
    this.seenIntro = true,
    this.seenNotifPrompt = true,
  });

  bool seenIntro;
  bool seenNotifPrompt;

  @override
  Future<bool> hasSeenIntro() async => seenIntro;

  @override
  Future<void> markIntroSeen() async {
    seenIntro = true;
  }

  @override
  Future<bool> hasSeenNotificationPrompt() async => seenNotifPrompt;

  @override
  Future<void> markNotificationPromptSeen() async {
    seenNotifPrompt = true;
  }
}

class _FakeNotificationService implements NotificationService {
  bool granted = false;
  final List<String> scheduled = [];
  final List<String> cancelled = [];

  @override
  Future<bool> areNotificationsEnabled() async => granted;

  @override
  Future<String?> getLaunchPayload() async => null;

  @override
  Future<void> cancelDeviceNotifications({
    required String deviceId,
    required List<String> scheduleIds,
  }) async {
    for (final s in scheduleIds) {
      cancelled.add('$deviceId:$s');
    }
  }

  @override
  Future<void> cancelFeedNotification({
    required String deviceId,
    required String scheduleId,
  }) async {
    cancelled.add('$deviceId:$scheduleId');
  }

  @override
  Future<void> initialize({
    void Function(String? payload)? onSelectNotification,
  }) async {}

  @override
  Future<bool> requestPermission() async {
    granted = true;
    return true;
  }

  @override
  Future<void> scheduleDailyFeedNotification({
    required String deviceId,
    required String deviceName,
    required String scheduleId,
    required int hour,
    required int minute,
  }) async {
    scheduled.add('$deviceId:$scheduleId:$hour.$minute');
  }

  @override
  Future<void> showProblemSummaryIfNeeded(
    List<AquaponicsDevice> devices,
  ) async {}
}

Future<void> _passIntroScreen(WidgetTester tester) async {
  expect(find.text('Ketuk untuk masuk'), findsOneWidget);
  await tester.tap(find.text('Ketuk untuk masuk'));
  await tester.pump();
  // Fase naik (1.2s) + fase surut (700ms)
  await tester.pump(const Duration(milliseconds: 1250));
  await tester.pump(const Duration(milliseconds: 750));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Animasi masuk: diam sebelum diketuk, lalu air naik dan surut setelah diketuk', (
    tester,
  ) async {
    final storage = _FakeIntroStorage(seenIntro: true, seenNotifPrompt: true);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          introStorageProvider.overrideWithValue(storage),
          notificationServiceProvider.overrideWithValue(
            _FakeNotificationService(),
          ),
        ],
        child: const AkuaponikApp(),
      ),
    );

    // Fase 1: layar loading diam menunggu ketukan, tanpa indikator muter, tanpa air
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Akuaponik Ku'), findsWidgets);
    expect(find.text('Ketuk untuk masuk'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(IntroOverlay),
        matching: find.byType(Material),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(IntroOverlay),
        matching: find.byType(CircularProgressIndicator),
      ),
      findsNothing,
    );
    expect(
      find.byKey(const Key('intro-wave-paint')),
      findsNothing,
    );

    // Setelah diketuk: air naik memenuhi layar lalu surut
    await tester.tap(find.text('Ketuk untuk masuk'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.byKey(const Key('intro-wave-paint')),
      findsOneWidget,
    );

    // Ketukan tambahan saat animasi berjalan diabaikan
    await tester.tap(find.byType(IntroOverlay));
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();

    expect(find.byType(IntroOverlay), findsNothing);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Dashboard'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Layar izin notifikasi tampil setelah ketuk intro pada buka pertama', (
    tester,
  ) async {
    final storage = _FakeIntroStorage(seenIntro: true, seenNotifPrompt: false);
    final notif = _FakeNotificationService();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          introStorageProvider.overrideWithValue(storage),
          notificationServiceProvider.overrideWithValue(notif),
        ],
        child: const AkuaponikApp(),
      ),
    );

    await _passIntroScreen(tester);

    expect(
      find.text('Aktifkan notifikasi supaya kamu diingatkan saat jadwal pakan.'),
      findsOneWidget,
    );
    expect(find.text('Aktifkan notifikasi'), findsOneWidget);
    expect(find.text('Nanti saja'), findsOneWidget);

    await tester.tap(find.text('Aktifkan notifikasi'));
    await tester.pumpAndSettle();

    expect(notif.granted, isTrue);
    expect(storage.seenNotifPrompt, isTrue);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Dashboard'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Daftar alat aman tanpa overflow di layar sempit dan font besar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.45)),
        child: ProviderScope(
          overrides: [
            introStorageProvider.overrideWithValue(_FakeIntroStorage()),
            notificationServiceProvider.overrideWithValue(
              _FakeNotificationService(),
            ),
          ],
          child: const AkuaponikApp(),
        ),
      ),
    );

    await _passIntroScreen(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Alat'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Daftar alat'), findsOneWidget);
    expect(find.text('Galon Samping'), findsOneWidget);
    expect(find.text('Kolam Belakang'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Navbar biru current, Panduan per kelompok, dan Dashboard Akuaponik Ku', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          introStorageProvider.overrideWithValue(_FakeIntroStorage()),
          notificationServiceProvider.overrideWithValue(
            _FakeNotificationService(),
          ),
        ],
        child: const AkuaponikApp(),
      ),
    );

    await _passIntroScreen(tester);

    expect(find.text('Akuaponik Ku'), findsOneWidget);
    expect(
      find.text(
        'Pelihara ikan dan tanam sayur dalam satu alat, pantau dan urus dari HP.',
      ),
      findsOneWidget,
    );
    expect(find.text('Apa itu akuaponik?'), findsOneWidget);
    expect(find.text('Ikan'), findsOneWidget);
    expect(find.text('Saringan'), findsOneWidget);
    expect(find.text('Tanaman'), findsOneWidget);
    expect(find.text('Yang bisa kamu lakukan'), findsOneWidget);

    final navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    final theme = Theme.of(tester.element(find.byType(NavigationBar)));
    expect(theme.navigationBarTheme.backgroundColor, AppColors.current);
    expect(theme.navigationBarTheme.indicatorColor, AppColors.foam);
    expect(navBar.destinations.length, 4);

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Panduan'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Alat dan bahan'), findsOneWidget);
    expect(find.text('Daya'), findsOneWidget);
    expect(find.text('Kendali'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Cara rakit'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Cara rakit'));
    await tester.pumpAndSettle();
    expect(
      find.text('Susun wadah: ikan di bawah, tanaman di atas, saringan di samping.'),
      findsOneWidget,
    );
  });

  testWidgets('Daftar alat, hapus alat dengan konfirmasi, dan pembatalan notifikasi', (
    tester,
  ) async {
    final notif = _FakeNotificationService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          introStorageProvider.overrideWithValue(_FakeIntroStorage()),
          notificationServiceProvider.overrideWithValue(notif),
        ],
        child: const AkuaponikApp(),
      ),
    );

    await _passIntroScreen(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Alat'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Daftar alat'), findsOneWidget);
    expect(find.text('Cek air kolam.'), findsOneWidget);

    await tester.tap(find.byTooltip('Menu alat').at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus alat'));
    await tester.pumpAndSettle();

    expect(find.text('Hapus Kolam Belakang?'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Hapus alat'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Kolam Belakang'), findsNothing);
    expect(notif.cancelled, isNotEmpty);

    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('Jadwal pakan: tambah, tolak duplikat, dan beri makan halus', (
    tester,
  ) async {
    final notif = _FakeNotificationService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          introStorageProvider.overrideWithValue(_FakeIntroStorage()),
          notificationServiceProvider.overrideWithValue(notif),
        ],
        child: const AkuaponikApp(),
      ),
    );

    await _passIntroScreen(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Alat'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Kolam Teras'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Kolam Teras'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.text('Beri makan'));
    await tester.pump();
    expect(find.text('Menunggu alat...'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Ikan sudah diberi makan.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));

    await tester.tap(find.text('Kontrol'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Jadwal pakan'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Tambah jadwal'),
      150,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(find.text('Tambah jadwal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tambah jadwal'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Simpan jadwal'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Pukul 12.00 WIB'), findsOneWidget);
    expect(notif.scheduled.any((e) => e.contains('12.0')), isTrue);
    await tester.pump(const Duration(seconds: 3));

    await tester.tap(find.text('Tambah jadwal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan jadwal'));
    await tester.pump();
    expect(find.text('Jadwal pukul 12.00 sudah ada.'), findsOneWidget);
  });

  testWidgets('Keadaan memuat, kosong, dan gagal pada daftar alat', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        introStorageProvider.overrideWithValue(_FakeIntroStorage()),
        notificationServiceProvider.overrideWithValue(
          _FakeNotificationService(),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const AkuaponikApp(),
      ),
    );
    await _passIntroScreen(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Alat'),
      ),
    );
    await tester.pumpAndSettle();

    container
        .read(devicesProvider.notifier)
        .setDebugViewMode(DevicesViewMode.loading);
    await tester.pump();
    expect(find.text('Memuat daftar alat...'), findsOneWidget);

    container
        .read(devicesProvider.notifier)
        .setDebugViewMode(DevicesViewMode.empty);
    await tester.pump();
    expect(
      find.text('Belum ada alat. Tambah pakai kode di layar alat.'),
      findsOneWidget,
    );

    container
        .read(devicesProvider.notifier)
        .setDebugViewMode(DevicesViewMode.error);
    await tester.pump();
    expect(find.text('Coba lagi'), findsOneWidget);
  });

  test('Ringkasan masalah log menyusun pesan singkat saat ada masalah', () {
    final devices = buildDebugMockDevices();
    final summary = LocalNotificationService.buildProblemSummaryMessage(devices);
    expect(summary, isNotNull);
    expect(summary, contains('Galon Samping'));
    expect(summary, contains('2 masalah'));

    final healthyOnly = [devices.first];
    expect(
      LocalNotificationService.buildProblemSummaryMessage(healthyOnly),
      isNull,
    );
  });
}
