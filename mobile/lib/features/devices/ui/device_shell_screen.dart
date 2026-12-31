import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/app_tokens.dart';
import '../data/device_models.dart';
import '../providers/devices_provider.dart';

class DeviceShellScreen extends ConsumerWidget {
  const DeviceShellScreen({
    super.key,
    required this.deviceId,
    required this.navigationShell,
  });

  final String deviceId;
  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(devicesProvider);
    final device = state.findById(deviceId);
    final titleText = device?.name ?? 'Alat';

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Kembali ke daftar alat',
          icon: const Icon(Symbols.arrow_back),
          onPressed: () => context.go('/alat'),
        ),
        titleSpacing: 0,
        title: InkWell(
          onTap: () => _showDevicePickerSheet(
            context: context,
            devices: state.sortedDevices,
            activeDeviceId: deviceId,
            activeTabIndex: navigationShell.currentIndex,
          ),
          borderRadius: BorderRadius.circular(AppRadius.control),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      titleText,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.screenTitle.copyWith(fontSize: 20),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  const Icon(
                    Symbols.keyboard_arrow_down,
                    size: 22,
                    color: AppColors.current,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) {
          navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          );
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Symbols.home),
            selectedIcon: Icon(Symbols.home),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Symbols.tune),
            selectedIcon: Icon(Symbols.tune),
            label: 'Kontrol',
          ),
          NavigationDestination(
            icon: Icon(Symbols.show_chart),
            selectedIcon: Icon(Symbols.show_chart),
            label: 'Grafik',
          ),
          NavigationDestination(
            icon: Icon(Symbols.receipt_long),
            selectedIcon: Icon(Symbols.receipt_long),
            label: 'Log',
          ),
        ],
      ),
    );
  }

  void _showDevicePickerSheet({
    required BuildContext context,
    required List<AquaponicsDevice> devices,
    required String activeDeviceId,
    required int activeTabIndex,
  }) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.foam,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.panel),
        ),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Pilih alat', style: AppTextStyles.sectionTitle),
                const SizedBox(height: AppSpacing.md),
                for (final item in devices) ...[
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.control),
                    ),
                    tileColor: item.id == activeDeviceId
                        ? AppColors.shallow
                        : Colors.transparent,
                    title: Text(item.name, style: AppTextStyles.body),
                    subtitle: Text(
                      item.isOffline
                          ? 'Offline'
                          : (item.isWaterEmpty ? 'Air kosong' : 'Online · Air penuh'),
                      style: AppTextStyles.caption.copyWith(
                        color: item.isWaterEmpty
                            ? AppColors.coral
                            : (item.isOffline
                                  ? AppColors.sand
                                  : AppColors.leaf),
                      ),
                    ),
                    trailing: item.id == activeDeviceId
                        ? const Icon(Symbols.check, color: AppColors.current)
                        : null,
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      if (item.id == activeDeviceId) return;
                      context.go(_routeForTab(item.id, activeTabIndex));
                    },
                  ),
                ],
                const Divider(),
                TextButton.icon(
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    context.go('/alat');
                  },
                  icon: const Icon(Symbols.devices),
                  label: const Text('Lihat semua alat'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _routeForTab(String targetDeviceId, int tabIndex) {
    return switch (tabIndex) {
      1 => '/alat/$targetDeviceId/kontrol',
      2 => '/alat/$targetDeviceId/grafik',
      3 => '/alat/$targetDeviceId/log',
      _ => '/alat/$targetDeviceId/beranda',
    };
  }
}
