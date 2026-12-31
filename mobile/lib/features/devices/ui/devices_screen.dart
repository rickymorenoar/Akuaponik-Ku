import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/state_views.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/app_tokens.dart';
import '../data/device_models.dart';
import '../providers/devices_provider.dart';

class DevicesScreen extends ConsumerWidget {
  const DevicesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(devicesProvider);
    final notifier = ref.read(devicesProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daftar alat'),
      ),
      body: switch (state.viewMode) {
        DevicesViewMode.loading => const AppLoadingView(
          message: 'Memuat daftar alat...',
        ),
        DevicesViewMode.empty => AppEmptyView(
          icon: Symbols.devices,
          message: 'Belum ada alat. Tambah pakai kode di layar alat.',
          actionLabel: 'Tambah alat',
          onAction: () => _showPairingFormSheet(context),
        ),
        DevicesViewMode.error => AppErrorView(
          message:
              state.errorMessage ?? 'Terjadi gangguan saat memuat daftar alat.',
          onRetry: notifier.refresh,
        ),
        DevicesViewMode.normal => _DevicesListBody(
          devices: state.sortedDevices,
          onRefresh: notifier.refresh,
          onAddDevice: () => _showPairingFormSheet(context),
        ),
      },
    );
  }
}

void _showPairingFormSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.foam,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppRadius.panel),
      ),
    ),
    builder: (context) => const _PairingFormSheet(),
  );
}

class _PairingFormSheet extends StatefulWidget {
  const _PairingFormSheet();

  @override
  State<_PairingFormSheet> createState() => _PairingFormSheetState();
}

class _PairingFormSheetState extends State<_PairingFormSheet> {
  final _codeController = TextEditingController();
  final _nameController = TextEditingController();
  String? _notice;

  @override
  void dispose() {
    _codeController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _submit() {
    final code = _codeController.text.trim();
    if (code.length < 8) {
      setState(() {
        _notice = 'Masukkan 8 karakter kode pairing dari LCD alat.';
      });
      return;
    }
    setState(() {
      _notice =
          'Belum tersambung ke server. Pairing akan aktif setelah API siap.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.xl,
        AppSpacing.xl,
        AppSpacing.xl + bottomInset,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Tambah alat', style: AppTextStyles.screenTitle),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Ketik kode pairing 8 karakter yang tampil di layar alat.',
            style: AppTextStyles.body.copyWith(color: AppColors.muted),
          ),
          const SizedBox(height: AppSpacing.lg),
          TextField(
            controller: _codeController,
            textCapitalization: TextCapitalization.characters,
            maxLength: 8,
            decoration: InputDecoration(
              labelText: 'Kode pairing',
              hintText: 'Contoh: A1B2C3D4',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.control),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _nameController,
            decoration: InputDecoration(
              labelText: 'Nama alat',
              hintText: 'Contoh: Kolam Teras',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.control),
              ),
            ),
          ),
          if (_notice != null) ...[
            const SizedBox(height: AppSpacing.md),
            AppNoticeBanner(
              icon: Symbols.info,
              message: _notice!,
              foregroundColor: AppColors.current,
              backgroundColor: AppColors.shallow,
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          FilledButton(
            onPressed: _submit,
            child: const Text('Sambungkan alat'),
          ),
        ],
      ),
    );
  }
}

class _DevicesListBody extends StatelessWidget {
  const _DevicesListBody({
    required this.devices,
    required this.onRefresh,
    required this.onAddDevice,
  });

  final List<AquaponicsDevice> devices;
  final Future<void> Function() onRefresh;
  final VoidCallback onAddDevice;

  @override
  Widget build(BuildContext context) {
    if (devices.isEmpty) {
      return AppEmptyView(
        icon: Symbols.devices,
        message: 'Belum ada alat. Tambah pakai kode di layar alat.',
        actionLabel: 'Tambah alat',
        onAction: onAddDevice,
      );
    }

    final problemCount = devices.where((d) => d.hasProblem).length;

    return Stack(
      children: [
        RefreshIndicator(
          color: AppColors.current,
          onRefresh: onRefresh,
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            children: [
              _DevicesSummaryBanner(
                totalCount: devices.length,
                problemCount: problemCount,
              ),
              const SizedBox(height: AppSpacing.xl),
              AnimatedSize(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeInOut,
                child: Column(
                  children: [
                    for (int i = 0; i < devices.length; i++) ...[
                      _DevicePanel(
                        key: ValueKey(devices[i].id),
                        device: devices[i],
                        onTap: () => context.push('/alat/${devices[i].id}'),
                        onDelete: () => _confirmDeleteDevice(
                          context,
                          devices[i],
                        ),
                      ),
                      if (i < devices.length - 1)
                        const SizedBox(height: AppSpacing.md),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              FilledButton.icon(
                onPressed: onAddDevice,
                icon: const Icon(Symbols.add),
                label: const Text('Tambah alat'),
              ),
              const SizedBox(height: AppSpacing.xxl),
            ],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Consumer(
            builder: (context, ref, _) {
              final feedback = ref.watch(
                devicesProvider.select((s) => s.feedback),
              );
              return ActionFeedbackOverlay(
                message: feedback?.message,
                isError: feedback?.isError ?? false,
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _confirmDeleteDevice(
    BuildContext context,
    AquaponicsDevice device,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.foam,
        title: Text('Hapus ${device.name}?'),
        content: Text(
          'Alat ${device.name} beserta jadwal dan riwayatnya akan ikut dihapus.',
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
            child: const Text('Hapus alat'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      final container = ProviderScope.containerOf(context);
      await container.read(devicesProvider.notifier).deleteDevice(device.id);
    }
  }
}

class _DevicesSummaryBanner extends StatelessWidget {
  const _DevicesSummaryBanner({
    required this.totalCount,
    required this.problemCount,
  });

  final int totalCount;
  final int problemCount;

  @override
  Widget build(BuildContext context) {
    final hasProblem = problemCount > 0;
    final statusColor = hasProblem ? AppColors.coral : AppColors.leaf;
    final statusIcon = hasProblem ? Symbols.warning : Symbols.check_circle;
    final summaryText = hasProblem
        ? '$totalCount alat · $problemCount perlu dicek'
        : '$totalCount alat · Semua normal';

    return Row(
      children: [
        Icon(statusIcon, size: 18, color: statusColor),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            summaryText,
            style: AppTextStyles.body.copyWith(
              color: statusColor,
              fontWeight: FontWeight.w600,
            ),
            softWrap: true,
          ),
        ),
      ],
    );
  }
}

class _DevicePanel extends StatelessWidget {
  const _DevicePanel({
    super.key,
    required this.device,
    required this.onTap,
    required this.onDelete,
  });

  final AquaponicsDevice device;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final statusInfo = _resolveStatus(device);
    final waterColor =
        device.isWaterEmpty ? AppColors.coral : AppColors.leaf;
    final waterText = device.isWaterEmpty ? 'Air kosong' : 'Air penuh';
    final waterIcon =
        device.isWaterEmpty ? Symbols.warning : Symbols.water_drop;
    final borderColor =
        device.hasDanger ? AppColors.coral : AppColors.border;

    final content = Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.lg,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.panel),
        border: Border.all(
          color: borderColor,
          width: device.hasDanger ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _SmallTankIndicator(isFull: !device.isWaterEmpty),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      device.name,
                      style: AppTextStyles.sectionTitle,
                      softWrap: true,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(
                            statusInfo.icon,
                            size: 15,
                            color: statusInfo.color,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            statusInfo.label,
                            style: AppTextStyles.caption.copyWith(
                              color: statusInfo.color,
                            ),
                            softWrap: true,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(waterIcon, size: 15, color: waterColor),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            waterText,
                            style: AppTextStyles.caption.copyWith(
                              color: waterColor,
                              fontWeight: FontWeight.w600,
                            ),
                            softWrap: true,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                flex: 2,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              device.temperatureC.toStringAsFixed(1),
                              style: AppTextStyles.sensorHero.copyWith(
                                fontSize: 32,
                              ),
                            ),
                            const SizedBox(width: 2),
                            Text(
                              '°C',
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.muted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Menu alat',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      icon: const Icon(
                        Symbols.more_vert,
                        color: AppColors.muted,
                      ),
                      onSelected: (value) {
                        if (value == 'delete') {
                          onDelete();
                        }
                      },
                      itemBuilder: (context) => const [
                        PopupMenuItem(
                          value: 'delete',
                          child: Text('Hapus alat'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (device.isWaterEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Cek air kolam.',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.coral,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );

    return Material(
      color: AppColors.shallow,
      borderRadius: BorderRadius.circular(AppRadius.panel),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.panel),
        child: device.isOffline
            ? Opacity(opacity: 0.65, child: content)
            : content,
      ),
    );
  }

  ({String label, Color color, IconData icon}) _resolveStatus(
    AquaponicsDevice device,
  ) {
    if (device.isOffline) {
      return (
        label: device.statusTimeLabel,
        color: AppColors.muted,
        icon: Symbols.cloud_off,
      );
    }
    if (device.isSleeping) {
      return (
        label: device.statusTimeLabel,
        color: AppColors.muted,
        icon: Symbols.bedtime,
      );
    }
    return (
      label: 'Online',
      color: AppColors.leaf,
      icon: Symbols.check_circle,
    );
  }
}

class _SmallTankIndicator extends StatelessWidget {
  const _SmallTankIndicator({required this.isFull});

  final bool isFull;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 34,
      height: 44,
      child: CustomPaint(
        painter: _SmallTankPainter(isFull: isFull),
      ),
    );
  }
}

class _SmallTankPainter extends CustomPainter {
  const _SmallTankPainter({required this.isFull});

  final bool isFull;

  @override
  void paint(Canvas canvas, Size size) {
    final outerRect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(6),
    );

    canvas.drawRRect(
      outerRect,
      Paint()
        ..color = AppColors.foam
        ..style = PaintingStyle.fill,
    );

    if (isFull) {
      final waterTop = size.height * 0.28;
      final waterRect = RRect.fromRectAndCorners(
        Rect.fromLTRB(2, waterTop, size.width - 2, size.height - 2),
        bottomLeft: const Radius.circular(4),
        bottomRight: const Radius.circular(4),
      );
      canvas.drawRRect(
        waterRect,
        Paint()
          ..color = AppColors.lagoon
          ..style = PaintingStyle.fill,
      );
    }

    canvas.drawRRect(
      outerRect,
      Paint()
        ..color = isFull ? AppColors.current : AppColors.coral
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _SmallTankPainter oldDelegate) {
    return oldDelegate.isFull != isFull;
  }
}
