import 'package:flutter/material.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'dart:math' as math;
import 'dart:async';

class VoiceVisualizer extends StatefulWidget {
  final ScreenScaler scaler;
  final Stream<double> dbStream;
  final bool isListening;

  const VoiceVisualizer({
    super.key,
    required this.scaler,
    required this.dbStream,
    required this.isListening,
  });

  @override
  State<VoiceVisualizer> createState() => _VoiceVisualizerState();
}

class _VoiceVisualizerState extends State<VoiceVisualizer>
    with TickerProviderStateMixin {
  late AnimationController _bounceController;
  late AnimationController _waveController;

  StreamSubscription<double>? _subscription;
  // Written from stream, read by AnimationController frames — zero setState
  double _currentVolume = 0.0;

  // When recording but silent, show wave at 1/3 amplitude instead of nothing
  static const double _idleWaveVolume = 0.25;

  static const int _barCount = 18;
  final List<double> _baseHeights = const [
    6, 10, 16, 22, 30, 40, 50, 60, 50, 40, 30, 22, 16, 10, 6, 10, 16, 22
  ];

  @override
  void initState() {
    super.initState();

    _bounceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();

    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat();

    _subscription = widget.dbStream.listen((db) {
      const double minDb = 35.0;
      const double maxDb = 75.0;
      final double clamped = db.clamp(minDb, maxDb);
      double factor = (clamped - minDb) / (maxDb - minDb);
      factor = math.pow(factor, 0.6).toDouble();
      // Direct write — no setState, AnimationController drives the next frame
      _currentVolume = factor;
    });
  }

  @override
  void didUpdateWidget(covariant VoiceVisualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Reset volume when mic stops so idle wave starts fresh
    if (!widget.isListening && oldWidget.isListening) {
      _currentVolume = 0.0;
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _bounceController.dispose();
    _waveController.dispose();
    super.dispose();
  }

  Widget _buildDots() {
    return AnimatedBuilder(
      animation: _bounceController,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: List.generate(3, (i) {
            final double phase = (_bounceController.value - i / 3.0) % 1.0;
            final double bounce = math.sin(phase * math.pi).clamp(0.0, 1.0);
            return Transform.translate(
              offset: Offset(0, -widget.scaler.h(8) * bounce),
              child: Container(
                margin: EdgeInsets.symmetric(horizontal: widget.scaler.w(5)),
                width: widget.scaler.w(10),
                height: widget.scaler.h(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF2EABFB).withValues(
                    alpha: 0.7 + 0.3 * bounce,
                  ),
                  shape: BoxShape.circle,
                ),
              ),
            );
          }),
        );
      },
    );
  }

  Widget _buildWave() {
    return AnimatedBuilder(
      animation: _waveController,
      builder: (context, _) {
        final double t = _waveController.value;
        // When silent: show idle wave at 1/3 amplitude
        // When speaking: show full amplitude based on actual volume
        final double displayVolume = math.max(_currentVolume, _idleWaveVolume);
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: List.generate(_barCount, (i) {
            final double phase = t * 2 * math.pi + (i * 0.4);
            final double wiggle = 0.4 + 0.6 * math.sin(phase).abs();
            final double height = widget.scaler.h(
              4.0 + (_baseHeights[i] - 4.0) * displayVolume * wiggle,
            );
            return Container(
              margin: EdgeInsets.symmetric(horizontal: widget.scaler.w(2.5)),
              width: widget.scaler.w(4),
              height: height,
              decoration: BoxDecoration(
                color: const Color(0xFF2EABFB),
                borderRadius: BorderRadius.circular(widget.scaler.r(2)),
              ),
            );
          }),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final double fixedHeight = widget.scaler.h(70);

    // crossFadeState is driven purely by widget.isListening.
    return RepaintBoundary(
      child: SizedBox(
        height: fixedHeight,
        child: AnimatedCrossFade(
          firstChild: SizedBox(
            height: fixedHeight,
            child: Center(child: _buildDots()),
          ),
          secondChild: SizedBox(
            height: fixedHeight,
            child: Center(child: _buildWave()),
          ),
          crossFadeState: widget.isListening
              ? CrossFadeState.showSecond
              : CrossFadeState.showFirst,
          duration: const Duration(milliseconds: 350),
          firstCurve: Curves.easeOut,
          secondCurve: Curves.easeIn,
          sizeCurve: Curves.easeInOut,
        ),
      ),
    );
  }
}
