import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/state_views.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/app_tokens.dart';
import '../../devices/data/device_models.dart';
import '../../devices/providers/devices_provider.dart';
import 'water_panel.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({
    super.key,
    required this.deviceId,
  });

  final String deviceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(devicesProvider);
    final notifier = ref.read(devicesProvider.notifier);

    if (state.viewMode == DevicesViewMode.loading) {
      return const AppLoadingView(message: 'Memuat data alat...');
    }

    if (state.viewMode == DevicesViewMode.error) {
      return AppErrorView(
        message: state.errorMessage ?? 'Gagal memuat data alat.',
        onRetry: notifier.refresh,
      );
    }

    final device = state.findById(deviceId);
    if (device == null) {
      return const AppEmptyView(
        icon: Symbols.devices,
        message: 'Alat tidak ditemukan atau belum ditambahkan.',
      );
    }

    final isFeedingWaiting = state.isWaiting('feed:${device.id}');
    final controlsDisabled =
        device.isOffline || device.isSleeping || isFeedingWaiting;

    return Stack(
      children: [
        Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                color: AppColors.current,
                onRefresh: notifier.refresh,
                child: ListView(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  children: [
                    _DeviceStatusLine(device: device),
                    if (_buildWarningBanner(device) case final banner?) ...[
                      const SizedBox(height: AppSpacing.xl),
                      banner,
                    ],
                    const SizedBox(height: AppSpacing.xxl),
                    WaterPanel(
                      temperatureC: device.temperatureC,
                      turbidityLabel: device.turbidityLabel,
                      waterLevel: device.waterLevel,
                      isOffline: device.isOffline,
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                    _PumpFilterSummary(device: device),
                  ],
                ),
              ),
            ),
            // Tombol "Beri makan" di atas navbar agar mudah dijangkau jempol
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.md,
                AppSpacing.xl,
                AppSpacing.lg,
              ),
              decoration: const BoxDecoration(
                color: AppColors.foam,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Pakan terakhir: ${device.lastFeedLabel}',
                    style: AppTextStyles.caption,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  FilledButton(
                    onPressed: controlsDisabled
                        ? null
                        : () => notifier.triggerFeed(device.id),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: isFeedingWaiting
                          ? const Row(
                              key: ValueKey('waiting'),
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.deep,
                                  ),
                                ),
                                SizedBox(width: AppSpacing.sm),
                                Text('Menunggu alat...'),
                              ],
                            )
                          : const Row(
                              key: ValueKey('ready'),
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Symbols.set_meal),
                                SizedBox(width: AppSpacing.sm),
                                Text('Beri makan'),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 92,
          child: ActionFeedbackOverlay(
            message: state.feedback?.message,
            isError: state.feedback?.isError ?? false,
          ),
        ),
      ],
    );
  }

  Widget? _buildWarningBanner(AquaponicsDevice device) {
    if (device.isWaterEmpty) {
      return const AppNoticeBanner(
        icon: Symbols.warning,
        levelLabel: 'Bahaya',
        message: 'Air habis. Pompa dimatikan, cek kolam.',
        foregroundColor: AppColors.coral,
        backgroundColor: AppColors.coralSurface,
      );
    }
    if (device.isOffline) {
      return AppNoticeBanner(
        icon: Symbols.cloud_off,
        levelLabel: 'Offline',
        message: device.statusTimeLabel,
        foregroundColor: AppColors.sand,
        backgroundColor: AppColors.sandSurface,
      );
    }
    return null;
  }
}

class _DeviceStatusLine extends StatelessWidget {
  const _DeviceStatusLine({required this.device});

  final AquaponicsDevice device;

  @override
  Widget build(BuildContext context) {
    final IconData icon;
    final Color color;
    final String statusText;

    if (device.isOffline) {
      icon = Symbols.cloud_off;
      color = AppColors.sand;
      statusText = device.statusTimeLabel;
    } else if (device.isSleeping) {
      icon = Symbols.bedtime;
      color = AppColors.muted;
      statusText = device.statusTimeLabel;
    } else {
      icon = Symbols.check_circle;
      color = AppColors.leaf;
      statusText = 'Online · ${device.statusTimeLabel}';
    }

    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            statusText,
            style: AppTextStyles.body.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

class _PumpFilterSummary extends StatelessWidget {
  const _PumpFilterSummary({required this.device});

  final AquaponicsDevice device;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.shallow,
        borderRadius: BorderRadius.circular(AppRadius.panel),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SummaryItem(
              icon: Symbols.water_pump,
              label: 'Pompa',
              value: device.pumpOn ? 'Menyala' : 'Mati',
              valueColor: device.pumpOn ? AppColors.leaf : AppColors.muted,
            ),
          ),
          Container(
            width: 1,
            height: 36,
            color: AppColors.border,
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: _SummaryItem(
              icon: Symbols.cleaning_services,
              label: 'Saringan',
              value: device.filterCleaning ? 'Membersihkan' : 'Siap',
              valueColor: device.filterCleaning
                  ? AppColors.current
                  : AppColors.deep,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryItem extends StatelessWidget {
  const _SummaryItem({
    required this.icon,
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.current),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppTextStyles.caption),
              const SizedBox(height: AppSpacing.xs),
              Text(
                value,
                style: AppTextStyles.body.copyWith(
                  color: valueColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
