import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/state_views.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/app_tokens.dart';
import '../../devices/providers/devices_provider.dart';

class HomeDashboardScreen extends ConsumerWidget {
  const HomeDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(devicesProvider);
    final notifier = ref.read(devicesProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
      ),
      body: switch (state.viewMode) {
        DevicesViewMode.loading => const AppLoadingView(
          message: 'Memuat ringkasan alat...',
        ),
        DevicesViewMode.error => AppErrorView(
          message:
              state.errorMessage ?? 'Terjadi gangguan saat memuat ringkasan.',
          onRetry: notifier.refresh,
        ),
        DevicesViewMode.empty || DevicesViewMode.normal => ListView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: [
            const Text(
              'Akuaponik Ku',
              style: AppTextStyles.screenTitle,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Pelihara ikan dan tanam sayur dalam satu alat, pantau dan urus dari HP.',
              style: AppTextStyles.body.copyWith(color: AppColors.muted),
            ),
            const SizedBox(height: AppSpacing.xxl),
            const Text(
              'Apa itu akuaponik?',
              style: AppTextStyles.sectionTitle,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Air kolam ikan dipompa ke saringan lalu ke tanaman. Kotoran ikan diubah bakteri jadi pupuk, tanaman menyerapnya, lalu air kembali ke kolam.',
              style: AppTextStyles.body.copyWith(color: AppColors.deep),
            ),
            const SizedBox(height: AppSpacing.lg),
            const _AquaponicsCycleDiagram(),
            const SizedBox(height: AppSpacing.xxl),
            const Text(
              'Yang bisa kamu lakukan',
              style: AppTextStyles.sectionTitle,
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: AppColors.shallow,
                borderRadius: BorderRadius.circular(AppRadius.panel),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _FeatureBullet(
                    icon: Symbols.thermostat,
                    text: 'Cek suhu, kekeruhan, dan air',
                  ),
                  SizedBox(height: AppSpacing.md),
                  _FeatureBullet(
                    icon: Symbols.set_meal,
                    text: 'Beri makan dan atur jadwal',
                  ),
                  SizedBox(height: AppSpacing.md),
                  _FeatureBullet(
                    icon: Symbols.water_pump,
                    text: 'Nyalakan pompa',
                  ),
                  SizedBox(height: AppSpacing.md),
                  _FeatureBullet(
                    icon: Symbols.cleaning_services,
                    text: 'Bersihkan saringan',
                  ),
                  SizedBox(height: AppSpacing.md),
                  _FeatureBullet(
                    icon: Symbols.notifications_active,
                    text: 'Terima pengingat dan peringatan',
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),
            const Text('Ringkasan alat', style: AppTextStyles.sectionTitle),
            const SizedBox(height: AppSpacing.md),
            _DevicesSummaryCard(
              totalCount: state.devices.length,
              problemCount: state.devices.where((d) => d.hasProblem).length,
              onTap: () => context.go('/alat'),
            ),
            const SizedBox(height: AppSpacing.xxl),
            const Divider(),
            const SizedBox(height: AppSpacing.lg),
            const Row(
              children: [
                Icon(Symbols.person, size: 18, color: AppColors.muted),
                SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Pembuat: Ricky Moreno',
                    style: AppTextStyles.caption,
                  ),
                ),
              ],
            ),
          ],
        ),
      },
    );
  }
}

class _AquaponicsCycleDiagram extends StatelessWidget {
  const _AquaponicsCycleDiagram();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.shallow,
        borderRadius: BorderRadius.circular(AppRadius.panel),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                child: _CycleNode(
                  icon: Symbols.set_meal,
                  label: 'Ikan',
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                child: Icon(
                  Symbols.arrow_forward,
                  size: 18,
                  color: AppColors.current,
                ),
              ),
              const Expanded(
                child: _CycleNode(
                  icon: Symbols.filter_alt,
                  label: 'Saringan',
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                child: Icon(
                  Symbols.arrow_forward,
                  size: 18,
                  color: AppColors.current,
                ),
              ),
              const Expanded(
                child: _CycleNode(
                  icon: Symbols.eco,
                  label: 'Tanaman',
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Symbols.keyboard_return,
                size: 16,
                color: AppColors.current,
              ),
              SizedBox(width: AppSpacing.xs),
              Flexible(
                child: Text(
                  'Air bersih kembali ke Ikan',
                  style: AppTextStyles.caption,
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CycleNode extends StatelessWidget {
  const _CycleNode({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: AppColors.foam,
        borderRadius: BorderRadius.circular(AppRadius.control),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 22, color: AppColors.current),
          const SizedBox(height: AppSpacing.xs),
          Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: AppColors.deep,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
            softWrap: true,
          ),
        ],
      ),
    );
  }
}

class _FeatureBullet extends StatelessWidget {
  const _FeatureBullet({
    required this.icon,
    required this.text,
  });

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 18, color: AppColors.current),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Text(text, style: AppTextStyles.body),
        ),
      ],
    );
  }
}

class _DevicesSummaryCard extends StatelessWidget {
  const _DevicesSummaryCard({
    required this.totalCount,
    required this.problemCount,
    required this.onTap,
  });

  final int totalCount;
  final int problemCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String title;
    final String subtitle;
    final IconData icon;
    final Color accentColor;

    if (totalCount == 0) {
      title = 'Belum ada alat';
      subtitle = 'Tambah pakai kode di layar alat.';
      icon = Symbols.devices;
      accentColor = AppColors.muted;
    } else if (problemCount > 0) {
      title = '$totalCount alat terpasang';
      subtitle = '$problemCount perlu dicek';
      icon = Symbols.warning;
      accentColor = AppColors.coral;
    } else {
      title = '$totalCount alat terpasang';
      subtitle = 'Semua normal';
      icon = Symbols.check_circle;
      accentColor = AppColors.leaf;
    }

    return Material(
      color: AppColors.shallow,
      borderRadius: BorderRadius.circular(AppRadius.panel),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.panel),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.panel),
            border: Border.all(
              color: problemCount > 0
                  ? AppColors.coral.withValues(alpha: 0.45)
                  : AppColors.border,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, size: 24, color: accentColor),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTextStyles.sectionTitle),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      subtitle,
                      style: AppTextStyles.body.copyWith(color: accentColor),
                    ),
                  ],
                ),
              ),
              const Icon(Symbols.chevron_right, color: AppColors.current),
            ],
          ),
        ),
      ),
    );
  }
}
