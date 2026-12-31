import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/notifications/notification_service.dart';
import '../../../core/widgets/state_views.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/app_tokens.dart';
import '../../devices/data/device_models.dart';
import '../../devices/providers/devices_provider.dart';

class ControlScreen extends ConsumerWidget {
  const ControlScreen({
    super.key,
    required this.deviceId,
  });

  final String deviceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(devicesProvider);
    final notifier = ref.read(devicesProvider.notifier);
    final notifEnabled = ref.watch(notificationPermissionProvider);

    if (state.viewMode == DevicesViewMode.loading) {
      return const AppLoadingView(message: 'Memuat kontrol alat...');
    }

    if (state.viewMode == DevicesViewMode.error) {
      return AppErrorView(
        message: state.errorMessage ?? 'Gagal memuat kontrol alat.',
        onRetry: notifier.refresh,
      );
    }

    final device = state.findById(deviceId);
    if (device == null) {
      return const AppEmptyView(
        icon: Symbols.devices,
        message: 'Alat tidak ditemukan.',
      );
    }

    final isPumpWaiting = state.isWaiting('pump:${device.id}');
    final isFilterWaiting = state.isWaiting('filter:${device.id}');
    final isFeedWaiting = state.isWaiting('feed:${device.id}');
    final controlsDisabled = device.isOffline || device.isSleeping;
    final pumpDisabled =
        controlsDisabled ||
        isPumpWaiting ||
        (device.isWaterEmpty && !device.pumpOn);

    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: [
            if (device.isOffline) ...[
              AppNoticeBanner(
                icon: Symbols.cloud_off,
                levelLabel: 'Offline',
                message: device.statusTimeLabel,
                foregroundColor: AppColors.sand,
                backgroundColor: AppColors.sandSurface,
              ),
              const SizedBox(height: AppSpacing.xl),
            ],
            if (!notifEnabled) ...[
              Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: AppColors.sandSurface,
                  borderRadius: BorderRadius.circular(AppRadius.panel),
                  border: Border.all(
                    color: AppColors.sand.withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Notifikasi pengingat jadwal pakan belum aktif.',
                      style: AppTextStyles.body,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    OutlinedButton.icon(
                      onPressed: () => ref
                          .read(notificationPermissionProvider.notifier)
                          .request(),
                      icon: const Icon(Symbols.notifications_active),
                      label: const Text('Aktifkan notifikasi'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
            ],
            const Text('Kontrol alat', style: AppTextStyles.sectionTitle),
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: AppColors.shallow,
                borderRadius: BorderRadius.circular(AppRadius.panel),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Symbols.water_pump, color: AppColors.current),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Pompa sirkulasi',
                              style: AppTextStyles.body,
                            ),
                            Text(
                              device.pumpOn ? 'Menyala' : 'Mati',
                              style: AppTextStyles.caption.copyWith(
                                color: device.pumpOn
                                    ? AppColors.leaf
                                    : AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      OutlinedButton(
                        onPressed: pumpDisabled
                            ? null
                            : () => notifier.togglePump(device.id),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child: isPumpWaiting
                              ? const Text(
                                  'Menunggu alat...',
                                  key: ValueKey('pump-wait'),
                                )
                              : Text(
                                  device.pumpOn
                                      ? 'Matikan pompa'
                                      : 'Nyalakan pompa',
                                  key: ValueKey('pump-${device.pumpOn}'),
                                ),
                        ),
                      ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                    child: Divider(),
                  ),
                  Row(
                    children: [
                      const Icon(
                        Symbols.cleaning_services,
                        color: AppColors.current,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Saringan', style: AppTextStyles.body),
                            Text(
                              device.filterCleaning
                                  ? 'Sedang membersihkan'
                                  : 'Siap',
                              style: AppTextStyles.caption,
                            ),
                          ],
                        ),
                      ),
                      OutlinedButton(
                        onPressed: (controlsDisabled ||
                                device.filterCleaning ||
                                isFilterWaiting)
                            ? null
                            : () => notifier.triggerCleanFilter(device.id),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child: isFilterWaiting
                              ? const Text(
                                  'Menunggu alat...',
                                  key: ValueKey('filter-wait'),
                                )
                              : const Text(
                                  'Bersihkan saringan',
                                  key: ValueKey('filter-ready'),
                                ),
                        ),
                      ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                    child: Divider(),
                  ),
                  Row(
                    children: [
                      const Icon(Symbols.set_meal, color: AppColors.current),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Pakan manual',
                              style: AppTextStyles.body,
                            ),
                            Text(
                              'Terakhir: ${device.lastFeedLabel}',
                              style: AppTextStyles.caption,
                            ),
                          ],
                        ),
                      ),
                      FilledButton(
                        onPressed: (controlsDisabled || isFeedWaiting)
                            ? null
                            : () => notifier.triggerFeed(device.id),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child: isFeedWaiting
                              ? const Text(
                                  'Menunggu alat...',
                                  key: ValueKey('feed-wait'),
                                )
                              : const Text(
                                  'Beri makan',
                                  key: ValueKey('feed-ready'),
                                ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),
            Row(
              children: [
                const Expanded(
                  child: Text('Jadwal pakan', style: AppTextStyles.sectionTitle),
                ),
                TextButton.icon(
                  onPressed: () => _showAddScheduleDialog(
                    context,
                    notifier,
                    device.id,
                  ),
                  icon: const Icon(Symbols.add),
                  label: const Text('Tambah jadwal'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            AnimatedSize(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeInOut,
              child: device.schedules.isEmpty
                  ? Container(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      decoration: BoxDecoration(
                        color: AppColors.shallow,
                        borderRadius: BorderRadius.circular(AppRadius.panel),
                      ),
                      child: Column(
                        children: [
                          Text(
                            'Belum ada jadwal pakan.',
                            style: AppTextStyles.body.copyWith(
                              color: AppColors.muted,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          OutlinedButton.icon(
                            onPressed: () => _showAddScheduleDialog(
                              context,
                              notifier,
                              device.id,
                            ),
                            icon: const Icon(Symbols.add),
                            label: const Text('Tambah jadwal'),
                          ),
                        ],
                      ),
                    )
                  : Container(
                      decoration: BoxDecoration(
                        color: AppColors.shallow,
                        borderRadius: BorderRadius.circular(AppRadius.panel),
                      ),
                      child: Column(
                        children: [
                          for (int i = 0; i < device.schedules.length; i++) ...[
                            _ScheduleRow(
                              schedule: device.schedules[i],
                              onToggle: (_) => notifier.toggleSchedule(
                                device.id,
                                device.schedules[i].id,
                              ),
                              onDelete: () => _confirmDeleteSchedule(
                                context,
                                notifier,
                                device.id,
                                device.schedules[i],
                              ),
                            ),
                            if (i < device.schedules.length - 1)
                              const Divider(),
                          ],
                        ],
                      ),
                    ),
            ),
            const SizedBox(height: AppSpacing.xxl),
            const Text('Batas sensor', style: AppTextStyles.sectionTitle),
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: AppColors.shallow,
                borderRadius: BorderRadius.circular(AppRadius.panel),
              ),
              child: Column(
                children: [
                  _ThresholdRow(
                    label: 'Peringatan suhu air',
                    value:
                        '${device.thresholds.tempWarningC.toStringAsFixed(1)} °C',
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                    child: Divider(),
                  ),
                  _ThresholdRow(
                    label: 'Bahaya suhu air',
                    value:
                        '${device.thresholds.tempDangerC.toStringAsFixed(1)} °C',
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                    child: Divider(),
                  ),
                  _ThresholdRow(
                    label: 'Peringatan kekeruhan',
                    value: device.thresholds.turbidityWarning,
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                    child: Divider(),
                  ),
                  _ThresholdRow(
                    label: 'Bahaya kekeruhan',
                    value: device.thresholds.turbidityDanger,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),
          ],
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: ActionFeedbackOverlay(
            message: state.feedback?.message,
            isError: state.feedback?.isError ?? false,
          ),
        ),
      ],
    );
  }

  Future<void> _confirmDeleteSchedule(
    BuildContext context,
    DevicesNotifier notifier,
    String deviceId,
    FeedScheduleItem schedule,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.foam,
        title: Text('Hapus jadwal pukul ${schedule.timeLabel}?'),
        content: const Text(
          'Pengingat untuk jadwal pakan ini juga akan dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.coral,
              foregroundColor: AppColors.foam,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await notifier.deleteSchedule(
        deviceId: deviceId,
        scheduleId: schedule.id,
      );
    }
  }

  Future<void> _showAddScheduleDialog(
    BuildContext context,
    DevicesNotifier notifier,
    String deviceId,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.foam,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.panel),
        ),
      ),
      builder: (sheetContext) => _AddScheduleSheet(
        onSave: (hour, minute, portions) => notifier.addSchedule(
          deviceId: deviceId,
          hour: hour,
          minute: minute,
          portions: portions,
        ),
      ),
    );
  }
}

class _ScheduleRow extends StatelessWidget {
  const _ScheduleRow({
    required this.schedule,
    required this.onToggle,
    required this.onDelete,
  });

  final FeedScheduleItem schedule;
  final ValueChanged<bool> onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pukul ${schedule.timeLabel} WIB',
                  style: AppTextStyles.tabularValue,
                ),
                Text(
                  '${schedule.portions} porsi · ${schedule.enabled ? 'Aktif' : 'Nonaktif'}',
                  style: AppTextStyles.caption,
                ),
              ],
            ),
          ),
          Switch(
            value: schedule.enabled,
            activeThumbColor: AppColors.current,
            onChanged: onToggle,
          ),
          IconButton(
            tooltip: 'Hapus jadwal',
            icon: const Icon(Symbols.delete, color: AppColors.coral),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}

class _AddScheduleSheet extends StatefulWidget {
  const _AddScheduleSheet({required this.onSave});

  final Future<String?> Function(int hour, int minute, int portions) onSave;

  @override
  State<_AddScheduleSheet> createState() => _AddScheduleSheetState();
}

class _AddScheduleSheetState extends State<_AddScheduleSheet> {
  int _hour = 12;
  int _minute = 0;
  int _portions = 1;
  String? _errorText;

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _hour, minute: _minute),
    );
    if (picked != null) {
      setState(() {
        _hour = picked.hour;
        _minute = picked.minute;
        _errorText = null;
      });
    }
  }

  Future<void> _submit() async {
    final error = await widget.onSave(_hour, _minute, _portions);
    if (!mounted) return;
    if (error != null) {
      setState(() => _errorText = error);
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final timeText =
        '${_hour.toString().padLeft(2, '0')}.${_minute.toString().padLeft(2, '0')} WIB';

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Tambah jadwal', style: AppTextStyles.screenTitle),
            const SizedBox(height: AppSpacing.lg),
            OutlinedButton.icon(
              onPressed: _pickTime,
              icon: const Icon(Symbols.schedule),
              label: Text('Jam pakan: $timeText'),
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                const Expanded(
                  child: Text('Jumlah porsi', style: AppTextStyles.body),
                ),
                IconButton(
                  tooltip: 'Kurangi porsi',
                  onPressed: _portions > 1
                      ? () => setState(() => _portions--)
                      : null,
                  icon: const Icon(Symbols.remove),
                ),
                Text(
                  '$_portions',
                  style: AppTextStyles.tabularValue,
                ),
                IconButton(
                  tooltip: 'Tambah porsi',
                  onPressed: _portions < 5
                      ? () => setState(() => _portions++)
                      : null,
                  icon: const Icon(Symbols.add),
                ),
              ],
            ),
            if (_errorText != null) ...[
              const SizedBox(height: AppSpacing.md),
              AppNoticeBanner(
                icon: Symbols.error,
                message: _errorText!,
                foregroundColor: AppColors.coral,
                backgroundColor: AppColors.coralSurface,
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            FilledButton(
              onPressed: _submit,
              child: const Text('Simpan jadwal'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThresholdRow extends StatelessWidget {
  const _ThresholdRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(label, style: AppTextStyles.body)),
        Text(value, style: AppTextStyles.tabularValue),
      ],
    );
  }
}
