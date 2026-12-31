import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/app_tokens.dart';
import '../../devices/data/device_models.dart';

/// Elemen khas dashboard: panel air yang tingginya mengikuti float switch
/// (penuh atau kosong, tanpa persentase karangan) dengan garis permukaan
/// bergelombang halus.
class WaterPanel extends StatefulWidget {
  const WaterPanel({
    super.key,
    required this.temperatureC,
    required this.turbidityLabel,
    required this.waterLevel,
    required this.isOffline,
  });

  final double temperatureC;
  final String turbidityLabel;
  final WaterLevelStatus waterLevel;
  final bool isOffline;

  @override
  State<WaterPanel> createState() => _WaterPanelState();
}

class _WaterPanelState extends State<WaterPanel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _waveController;

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimationState();
  }

  @override
  void didUpdateWidget(covariant WaterPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAnimationState();
  }

  void _syncAnimationState() {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations || widget.isOffline) {
      _waveController.stop();
    } else if (!_waveController.isAnimating) {
      _waveController.repeat();
    }
  }

  @override
  void dispose() {
    _waveController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isFull = widget.waterLevel == WaterLevelStatus.full;
    final fillRatio = isFull ? 0.68 : 0.16;
    final waterText = isFull ? 'Air penuh' : 'Air kosong';
    final waterColor = isFull ? AppColors.leaf : AppColors.coral;
    final waterIcon = isFull ? Symbols.water_drop : Symbols.warning;

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.panel),
      child: Container(
        width: double.infinity,
        height: 210,
        decoration: BoxDecoration(
          color: AppColors.foam,
          borderRadius: BorderRadius.circular(AppRadius.panel),
          border: Border.all(color: AppColors.border),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedBuilder(
              animation: _waveController,
              builder: (context, _) {
                return CustomPaint(
                  painter: _WaterSurfacePainter(
                    fillRatio: fillRatio,
                    phase: _waveController.value * 2 * math.pi,
                    fillColor: isFull
                        ? AppColors.shallow
                        : AppColors.coralSurface,
                    crestColor:
                        isFull ? AppColors.lagoon : AppColors.coral,
                  ),
                );
              },
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Suhu air',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.deep,
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(waterIcon, size: 16, color: waterColor),
                          const SizedBox(width: AppSpacing.xs),
                          Text(
                            waterText,
                            style: AppTextStyles.caption.copyWith(
                              color: waterColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        widget.temperatureC.toStringAsFixed(1),
                        style: AppTextStyles.sensorHero,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        '°C',
                        style: AppTextStyles.screenTitle.copyWith(
                          color: AppColors.muted,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      const Icon(
                        Symbols.opacity,
                        size: 16,
                        color: AppColors.current,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        'Kekeruhan: ${widget.turbidityLabel}',
                        style: AppTextStyles.body.copyWith(
                          color: AppColors.deep,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WaterSurfacePainter extends CustomPainter {
  const _WaterSurfacePainter({
    required this.fillRatio,
    required this.phase,
    required this.fillColor,
    required this.crestColor,
  });

  final double fillRatio;
  final double phase;
  final Color fillColor;
  final Color crestColor;

  @override
  void paint(Canvas canvas, Size size) {
    final baseY = size.height * (1.0 - fillRatio);
    final fillPath = Path()..moveTo(0, size.height);
    final crestPath = Path();
    const amplitude = 5.0;

    for (double x = 0; x <= size.width; x += 6) {
      final y =
          baseY + math.sin((x / size.width) * 2 * math.pi + phase) * amplitude;
      fillPath.lineTo(x, y);
      if (x == 0) {
        crestPath.moveTo(x, y);
      } else {
        crestPath.lineTo(x, y);
      }
    }

    fillPath
      ..lineTo(size.width, size.height)
      ..close();

    canvas.drawPath(
      fillPath,
      Paint()
        ..color = fillColor
        ..style = PaintingStyle.fill,
    );

    canvas.drawPath(
      crestPath,
      Paint()
        ..color = crestColor
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _WaterSurfacePainter oldDelegate) {
    return oldDelegate.fillRatio != fillRatio ||
        oldDelegate.phase != phase ||
        oldDelegate.fillColor != fillColor ||
        oldDelegate.crestColor != crestColor;
  }
}
