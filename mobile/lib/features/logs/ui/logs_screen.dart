import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/state_views.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/app_tokens.dart';
import '../../devices/data/device_models.dart';
import '../../devices/providers/devices_provider.dart';

class LogsScreen extends ConsumerStatefulWidget {
  const LogsScreen({
    super.key,
    required this.deviceId,
  });

  final String deviceId;

  @override
  ConsumerState<LogsScreen> createState() => _LogsScreenState();
}

class _LogsScreenState extends ConsumerState<LogsScreen> {
  LogLevel? _selectedFilter;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(devicesProvider);
    final notifier = ref.read(devicesProvider.notifier);

    if (state.viewMode == DevicesViewMode.loading) {
      return const AppLoadingView(message: 'Memuat riwayat log...');
    }

    if (state.viewMode == DevicesViewMode.error) {
      return AppErrorView(
        message: state.errorMessage ?? 'Gagal memuat riwayat log.',
        onRetry: notifier.refresh,
      );
    }

    final device = state.findById(widget.deviceId);
    if (device == null) {
      return const AppEmptyView(
        icon: Symbols.devices,
        message: 'Alat tidak ditemukan.',
      );
    }

    final filteredLogs = _selectedFilter == null
        ? device.logs
        : device.logs.where((log) => log.level == _selectedFilter).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (device.isOffline)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.xl,
              AppSpacing.xl,
              0,
            ),
            child: AppNoticeBanner(
              icon: Symbols.cloud_off,
              levelLabel: 'Offline',
              message: device.statusTimeLabel,
              foregroundColor: AppColors.sand,
              backgroundColor: AppColors.sandSurface,
            ),
          ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.xl,
            AppSpacing.xl,
            AppSpacing.md,
          ),
          child: Row(
            children: [
              _FilterChipButton(
                label: 'Semua',
                selected: _selectedFilter == null,
                onTap: () => setState(() => _selectedFilter = null),
              ),
              const SizedBox(width: AppSpacing.sm),
              _FilterChipButton(
                label: 'Bahaya',
                selected: _selectedFilter == LogLevel.danger,
                onTap: () => setState(() => _selectedFilter = LogLevel.danger),
              ),
              const SizedBox(width: AppSpacing.sm),
              _FilterChipButton(
                label: 'Peringatan',
                selected: _selectedFilter == LogLevel.warning,
                onTap: () => setState(() => _selectedFilter = LogLevel.warning),
              ),
              const SizedBox(width: AppSpacing.sm),
              _FilterChipButton(
                label: 'Normal',
                selected: _selectedFilter == LogLevel.safe,
                onTap: () => setState(() => _selectedFilter = LogLevel.safe),
              ),
            ],
          ),
        ),
        const Divider(),
        Expanded(
          child: filteredLogs.isEmpty
              ? const AppEmptyView(
                  icon: Symbols.receipt_long,
                  message: 'Belum ada catatan pada filter ini.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  itemCount: filteredLogs.length,
                  separatorBuilder: (_, _) => const Divider(),
                  itemBuilder: (context, index) {
                    final log = filteredLogs[index];
                    final meta = _levelMeta(log.level);
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.md,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(meta.icon, size: 18, color: meta.color),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      meta.label,
                                      style: AppTextStyles.caption.copyWith(
                                        color: meta.color,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      log.timeLabel,
                                      style: AppTextStyles.caption,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(log.message, style: AppTextStyles.body),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  ({String label, Color color, IconData icon}) _levelMeta(LogLevel level) {
    return switch (level) {
      LogLevel.danger => (
        label: 'Bahaya',
        color: AppColors.coral,
        icon: Symbols.error,
      ),
      LogLevel.warning => (
        label: 'Peringatan',
        color: AppColors.sand,
        icon: Symbols.warning,
      ),
      LogLevel.safe => (
        label: 'Normal',
        color: AppColors.leaf,
        icon: Symbols.check_circle,
      ),
    };
  }
}

class _FilterChipButton extends StatelessWidget {
  const _FilterChipButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        backgroundColor: selected ? AppColors.lagoon : AppColors.foam,
        foregroundColor: AppColors.deep,
      ),
      onPressed: onTap,
      child: Text(label),
    );
  }
}
