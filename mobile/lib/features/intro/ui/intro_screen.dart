import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/app_tokens.dart';

class _PendingNotificationRouteNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setRoute(String? route) => state = route;
}

/// Menyimpan rute tujuan dari ketukan notifikasi saat cold start
/// agar setelah pengguna mengetuk layar pembuka, langsung menuju rute itu.
final pendingNotificationRouteProvider =
    NotifierProvider<_PendingNotificationRouteNotifier, String?>(
  _PendingNotificationRouteNotifier.new,
);

enum _IntroPhase {
  idle,
  rising,
  receding,
  done,
}

class IntroOverlay extends ConsumerStatefulWidget {
  const IntroOverlay({
    super.key,
    required this.onBeforeRecede,
    required this.onFinished,
  });

  /// Dipanggil tepat saat air memenuhi layar (sebelum surut) agar rute tujuan
  /// di belakang overlay sudah siap ditampilkan.
  final Future<void> Function() onBeforeRecede;
  final VoidCallback onFinished;

  @override
  ConsumerState<IntroOverlay> createState() => _IntroOverlayState();
}

class _IntroOverlayState extends ConsumerState<IntroOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _riseController;
  late final AnimationController _recedeController;
  late final AnimationController _waveController;

  _IntroPhase _phase = _IntroPhase.idle;
  bool _tapLocked = false;

  @override
  void initState() {
    super.initState();
    _riseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _recedeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );

    _riseController.addStatusListener((status) async {
      if (status == AnimationStatus.completed && mounted) {
        await widget.onBeforeRecede();
        if (!mounted) return;
        setState(() => _phase = _IntroPhase.receding);
        _recedeController.forward(from: 0);
      }
    });

    _recedeController.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        _waveController.stop();
        setState(() => _phase = _IntroPhase.done);
        widget.onFinished();
      }
    });
  }

  Future<void> _handleTap() async {
    if (_tapLocked || _phase != _IntroPhase.idle) return;
    _tapLocked = true;

    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      await widget.onBeforeRecede();
      if (!mounted) return;
      setState(() => _phase = _IntroPhase.done);
      widget.onFinished();
      return;
    }

    setState(() => _phase = _IntroPhase.rising);
    _waveController.repeat();
    _riseController.forward(from: 0);
  }

  @override
  void dispose() {
    _riseController.dispose();
    _recedeController.dispose();
    _waveController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_phase == _IntroPhase.done) {
      return const SizedBox.shrink();
    }

    return Material(
      type: MaterialType.transparency,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _handleTap,
        child: AnimatedBuilder(
        animation: Listenable.merge([
          _riseController,
          _recedeController,
          _waveController,
        ]),
        builder: (context, _) {
          final double waterLevel;
          final double backdropOpacity;
          final double titleOpacity;
          final double loadingOpacity;

          switch (_phase) {
            case _IntroPhase.idle:
              waterLevel = 0.0;
              backdropOpacity = 1.0;
              titleOpacity = 1.0;
              loadingOpacity = 1.0;
            case _IntroPhase.rising:
              waterLevel = Curves.easeInOutCubic.transform(_riseController.value);
              backdropOpacity = 1.0;
              titleOpacity = 1.0;
              loadingOpacity =
                  1.0 - (_riseController.value * 3.5).clamp(0.0, 1.0);
            case _IntroPhase.receding:
              waterLevel =
                  1.0 - Curves.easeInOutCubic.transform(_recedeController.value);
              backdropOpacity = 0.0;
              titleOpacity =
                  1.0 - (_recedeController.value * 1.8).clamp(0.0, 1.0);
              loadingOpacity = 0.0;
            case _IntroPhase.done:
              waterLevel = 0.0;
              backdropOpacity = 0.0;
              titleOpacity = 0.0;
              loadingOpacity = 0.0;
          }

          return Stack(
            fit: StackFit.expand,
            children: [
              if (backdropOpacity > 0)
                ColoredBox(
                  color: AppColors.foam.withValues(alpha: backdropOpacity),
                ),
              if (_phase == _IntroPhase.rising || _phase == _IntroPhase.receding)
                CustomPaint(
                  key: const Key('intro-wave-paint'),
                  painter: _DoubleWavePainter(
                    levelProgress: waterLevel,
                    phase: _waveController.value * 2 * math.pi,
                  ),
                ),
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xl,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Opacity(
                        opacity: titleOpacity,
                        child: Text(
                          'Akuaponik Ku',
                          style: AppTextStyles.screenTitle.copyWith(
                            color: AppColors.deep,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Opacity(
                        opacity: loadingOpacity,
                        child: Text(
                          'Ketuk untuk masuk',
                          style: AppTextStyles.body.copyWith(
                            color: AppColors.muted,
                            fontWeight: FontWeight.w500,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
    );
  }
}

class _DoubleWavePainter extends CustomPainter {
  const _DoubleWavePainter({
    required this.levelProgress,
    required this.phase,
  });

  final double levelProgress;
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    _drawWaveLayer(
      canvas: canvas,
      size: size,
      baseY: size.height * (1.06 - (1.14 * levelProgress)) - 10,
      amplitude: 10,
      wavelengthFactor: 1.25,
      layerPhase: phase * 0.85 + 1.1,
      fillColor: AppColors.lagoon.withValues(alpha: 0.4),
      crestColor: AppColors.lagoon.withValues(alpha: 0.7),
    );

    _drawWaveLayer(
      canvas: canvas,
      size: size,
      baseY: size.height * (1.06 - (1.14 * levelProgress)),
      amplitude: 8,
      wavelengthFactor: 1.5,
      layerPhase: phase,
      fillColor: AppColors.shallow,
      crestColor: AppColors.lagoon,
    );
  }

  void _drawWaveLayer({
    required Canvas canvas,
    required Size size,
    required double baseY,
    required double amplitude,
    required double wavelengthFactor,
    required double layerPhase,
    required Color fillColor,
    required Color crestColor,
  }) {
    final fillPath = Path()..moveTo(0, size.height);
    final crestPath = Path();
    final wavelength = size.width / wavelengthFactor;

    for (double x = 0; x <= size.width; x += 6) {
      final y = baseY +
          math.sin((x / wavelength) * 2 * math.pi + layerPhase) * amplitude;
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
  bool shouldRepaint(covariant _DoubleWavePainter oldDelegate) {
    return oldDelegate.levelProgress != levelProgress ||
        oldDelegate.phase != phase;
  }
}
