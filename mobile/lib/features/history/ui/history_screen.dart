import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/state_views.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/app_tokens.dart';
import '../../devices/data/device_models.dart';
import '../../devices/providers/devices_provider.dart';

enum HistoryRange { h24, d7 }

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({
    super.key,
    required this.deviceId,
  });

  final String deviceId;

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  HistoryRange _range = HistoryRange.h24;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(devicesProvider);
    final notifier = ref.read(devicesProvider.notifier);

    if (state.viewMode == DevicesViewMode.loading) {
      return const AppLoadingView(message: 'Memuat grafik...');
    }

    if (state.viewMode == DevicesViewMode.error) {
      return AppErrorView(
        message: state.errorMessage ?? 'Gagal memuat riwayat sensor.',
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

    final points =
        _range == HistoryRange.h24 ? device.history24h : device.history7d;

    return ListView(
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
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  backgroundColor: _range == HistoryRange.h24
                      ? AppColors.lagoon
                      : AppColors.foam,
                  foregroundColor: AppColors.deep,
                ),
                onPressed: () => setState(() => _range = HistoryRange.h24),
                child: const Text('24 jam'),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  backgroundColor: _range == HistoryRange.d7
                      ? AppColors.lagoon
                      : AppColors.foam,
                  foregroundColor: AppColors.deep,
                ),
                onPressed: () => setState(() => _range = HistoryRange.d7),
                child: const Text('7 hari'),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xxl),
        if (points.isEmpty)
          const AppEmptyView(
            icon: Symbols.show_chart,
            message: 'Belum ada data grafik untuk rentang ini.',
          )
        else ...[
          const Text('Suhu air (°C)', style: AppTextStyles.sectionTitle),
          const SizedBox(height: AppSpacing.md),
          _SensorLineChartPanel(
            points: points,
            valueSelector: (p) => p.temperatureC,
            minY: 22,
            maxY: 34,
          ),
          const SizedBox(height: AppSpacing.xxl),
          const Text(
            'Kekeruhan (nilai relatif)',
            style: AppTextStyles.sectionTitle,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Nilai relatif sensor tanpa satuan NTU.',
            style: AppTextStyles.caption,
          ),
          const SizedBox(height: AppSpacing.md),
          _SensorLineChartPanel(
            points: points,
            valueSelector: (p) => p.turbidityIndex,
            minY: 0,
            maxY: 100,
          ),
        ],
      ],
    );
  }
}

class _SensorLineChartPanel extends StatelessWidget {
  const _SensorLineChartPanel({
    required this.points,
    required this.valueSelector,
    required this.minY,
    required this.maxY,
  });

  final List<SensorReadingPoint> points;
  final double Function(SensorReadingPoint) valueSelector;
  final double minY;
  final double maxY;

  @override
  Widget build(BuildContext context) {
    final spots = [
      for (int i = 0; i < points.length; i++)
        FlSpot(i.toDouble(), valueSelector(points[i])),
    ];

    return Container(
      height: 200,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: AppColors.shallow,
        borderRadius: BorderRadius.circular(AppRadius.panel),
      ),
      child: LineChart(
        LineChartData(
          minY: minY,
          maxY: maxY,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) => const FlLine(
              color: AppColors.border,
              strokeWidth: 1,
            ),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 36,
                getTitlesWidget: (value, meta) => Text(
                  value.toInt().toString(),
                  style: AppTextStyles.caption,
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: 1,
                reservedSize: 28,
                getTitlesWidget: (value, meta) {
                  final idx = value.toInt();
                  if (idx < 0 || idx >= points.length) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: Text(
                      points[idx].label,
                      style: AppTextStyles.caption,
                    ),
                  );
                },
              ),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              curveSmoothness: 0.25,
              color: AppColors.current,
              barWidth: 2.5,
              dotData: const FlDotData(show: true),
              belowBarData: BarAreaData(
                show: true,
                color: AppColors.lagoon.withValues(alpha: 0.28),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
