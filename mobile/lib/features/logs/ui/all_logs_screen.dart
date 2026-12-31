import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/state_views.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/app_tokens.dart';
import '../../devices/data/device_models.dart';
import '../../devices/providers/devices_provider.dart';

class AllLogsScreen extends ConsumerStatefulWidget {
  const AllLogsScreen({super.key});

  @override
  ConsumerState<AllLogsScreen> createState() => _AllLogsScreenState();
}

class _AllLogsScreenState extends ConsumerState<AllLogsScreen> {
  String? _selectedDeviceId;
  LogLevel? _selectedLevel;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(devicesProvider);
    final notifier = ref.read(devicesProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Log'),
      ),
      body: switch (state.viewMode) {
        DevicesViewMode.loading => const AppLoadingView(
          message: 'Memuat riwayat log...',
        ),
        DevicesViewMode.error => AppErrorView(
          message: state.errorMessage ?? 'Gagal memuat log.',
          onRetry: notifier.refresh,
        ),
        DevicesViewMode.empty => const AppEmptyView(
          icon: Symbols.receipt_long,
          message: 'Belum ada alat. Tambah pakai kode di layar alat.',
        ),
        DevicesViewMode.normal => _buildBody(state.devices),
      },
    );
  }

  Widget _buildBody(List<AquaponicsDevice> devices) {
    final entries = <({String deviceName, DeviceLogItem log})>[];
    for (final device in devices) {
      if (_selectedDeviceId != null && device.id != _selectedDeviceId) {
        continue;
      }
      for (final log in device.logs) {
        if (_selectedLevel != null && log.level != _selectedLevel) {
          continue;
        }
        entries.add((deviceName: device.name, log: log));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.lg,
            AppSpacing.xl,
            AppSpacing.sm,
          ),
          child: Row(
            children: [
              _FilterButton(
                label: 'Semua alat',
                selected: _selectedDeviceId == null,
                onTap: () => setState(() => _selectedDeviceId = null),
              ),
              for (final device in devices) ...[
                const SizedBox(width: AppSpacing.sm),
                _FilterButton(
                  label: device.name,
                  selected: _selectedDeviceId == device.id,
                  onTap: () => setState(() => _selectedDeviceId = device.id),
                ),
              ],
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.xs,
            AppSpacing.xl,
            AppSpacing.md,
          ),
          child: Row(
            children: [
              _FilterButton(
                label: 'Semua level',
                selected: _selectedLevel == null,
                onTap: () => setState(() => _selectedLevel = null),
              ),
              const SizedBox(width: AppSpacing.sm),
              _FilterButton(
                label: 'Bahaya',
                selected: _selectedLevel == LogLevel.danger,
                onTap: () => setState(() => _selectedLevel = LogLevel.danger),
              ),
              const SizedBox(width: AppSpacing.sm),
              _FilterButton(
                label: 'Peringatan',
                selected: _selectedLevel == LogLevel.warning,
                onTap: () => setState(() => _selectedLevel = LogLevel.warning),
              ),
              const SizedBox(width: AppSpacing.sm),
              _FilterButton(
                label: 'Normal',
                selected: _selectedLevel == LogLevel.safe,
                onTap: () => setState(() => _selectedLevel = LogLevel.safe),
              ),
            ],
          ),
        ),
        const Divider(),
        Expanded(
          child: entries.isEmpty
              ? const AppEmptyView(
                  icon: Symbols.receipt_long,
                  message: 'Belum ada catatan pada filter ini.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  itemCount: entries.length,
                  separatorBuilder: (_, _) => const Divider(),
                  itemBuilder: (context, index) {
                    final item = entries[index];
                    final meta = _levelMeta(item.log.level);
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
                                      item.deviceName,
                                      style: AppTextStyles.caption.copyWith(
                                        color: AppColors.deep,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Text(
                                      meta.label,
                                      style: AppTextStyles.caption.copyWith(
                                        color: meta.color,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      item.log.timeLabel,
                                      style: AppTextStyles.caption,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  item.log.message,
                                  style: AppTextStyles.body,
                                ),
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

class _FilterButton extends StatelessWidget {
  const _FilterButton({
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
