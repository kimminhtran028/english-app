import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

import 'package:mingo_games/core/services/streak_service.dart';

class StreakCelebrationOverlay extends StatefulWidget {
  final Widget child;

  const StreakCelebrationOverlay({super.key, required this.child});

  @override
  State<StreakCelebrationOverlay> createState() =>
      _StreakCelebrationOverlayState();
}

class _StreakCelebrationOverlayState extends State<StreakCelebrationOverlay>
    with SingleTickerProviderStateMixin {
  static const _scaleUpDuration = Duration(milliseconds: 1200);
  static const _visibleHoldDuration = Duration(milliseconds: 400);
  static const _scaleDownDuration = Duration(milliseconds: 350);

  final StreakService _streakService = StreakService();
  late final AudioPlayer _sfxPlayer;

  late final AnimationController _scaleController = AnimationController(
    vsync: this,
    duration: _scaleUpDuration + _visibleHoldDuration + _scaleDownDuration,
  );

  late final Animation<double> _scaleAnimation = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 0.2,
        end: 1.8,
      ).chain(CurveTween(curve: Curves.easeOutBack)),
      weight: _scaleUpDuration.inMilliseconds.toDouble(),
    ),
    TweenSequenceItem(
      tween: ConstantTween<double>(1.8),
      weight: _visibleHoldDuration.inMilliseconds.toDouble(),
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 1.8,
        end: 0.6,
      ).chain(CurveTween(curve: Curves.easeIn)),
      weight: _scaleDownDuration.inMilliseconds.toDouble(),
    ),
  ]).animate(_scaleController);

  StreamSubscription<StreakCelebration>? _subscription;
  Timer? _hideTimer;
  bool _isVisible = false;
  StreakCelebration? _currentCelebration;

  @override
  void initState() {
    super.initState();
    _subscription = _streakService.celebrationStream.listen(_onCelebration);
    _sfxPlayer = AudioPlayer();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _subscription?.cancel();
    _scaleController.dispose();
    _sfxPlayer.dispose();
    super.dispose();
  }

  void _onCelebration(StreakCelebration celebration) {
    _hideTimer?.cancel();
    setState(() {
      _currentCelebration = celebration;
      _isVisible = true;
    });
    _scaleController.forward(from: 0);
    _playCelebrationSound(); // Fire and forget - không chờ đợi

    _hideTimer = Timer(
      _scaleUpDuration + _visibleHoldDuration + _scaleDownDuration,
      () {
        if (!mounted) return;
        setState(() {
          _isVisible = false;
          _currentCelebration = null;
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final mediaSize = MediaQuery.of(context).size;
    final overlaySize = (mediaSize.shortestSide * 0.4).clamp(140.0, 360.0);

    return Stack(
      children: [
        widget.child,
        IgnorePointer(
          ignoring: true,
          child: AnimatedOpacity(
            opacity: _isVisible ? 1 : 0,
            duration: const Duration(milliseconds: 200),
            child: Align(
              alignment: Alignment.center,
              child: SizedBox(
                width: overlaySize,
                height: overlaySize,
                child: ScaleTransition(
                  scale: _scaleAnimation,
                  child:
                      _isVisible ? _buildAnimation() : const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAnimation() {
    final celebration = _currentCelebration;
    if (celebration == null) {
      return const SizedBox.shrink();
    }

    return Lottie.asset('assets/animations/streak_1.json', repeat: false);
  }

  void _playCelebrationSound() {
    // Fire and forget - chạy async mà không chờ đợi
    () async {
      try {
        await _sfxPlayer.stop();
        await _sfxPlayer.setPlayerMode(PlayerMode.lowLatency);
        await _sfxPlayer.setReleaseMode(ReleaseMode.stop);
        // await _sfxPlayer.play(AssetSource('sounds/correct.mp3'));
      } catch (e) {
        debugPrint('Error playing streak sound: $e');
      }
    }();
  }
}
