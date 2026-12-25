import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:mingo_games/web/net_image.dart';
import 'package:mingo_games/utils/screen_scaler.dart';

import 'package:mingo_games/utils/sound_service.dart';

class MysteryBox extends StatefulWidget {
  const MysteryBox({
    super.key,
    required this.isVisible,
    required this.onTap,
    this.onStartOpening,
    this.size,
    this.isCompleted = false,
    this.isLocked = false,
    this.imageUrl,
    this.composition,
  });

  // Shared static lock: prevents any box from opening while another is already opening.
  // Must be reset by the parent Screen after dialog closes.
  static bool anyBoxOpening = false;

  final bool isVisible;
  final VoidCallback onTap;
  final VoidCallback? onStartOpening;
  final double? size;
  final bool isCompleted;
  final bool isLocked;
  final String? imageUrl;
  final LottieComposition? composition;

  @override
  State<MysteryBox> createState() => _MysteryBoxState();
}

class _MysteryBoxState extends State<MysteryBox> with TickerProviderStateMixin {
  static const double _box2OpeningStartProgress = 32 / 150;
  static const double _dialogDelayProgress = 0.7;

  late final AnimationController _controller;
  late final AnimationController _shakeController;
  late final Animation<double> _shakeAnimation;
  late final Animation<double> _bobAnimation;
  late final Animation<double> _scaleAnimation;
  late ScreenScaler scaler;
  double _openingStartProgress = _box2OpeningStartProgress;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
    if (widget.composition != null) {
      _configureComposition(widget.composition!);
    }

    // Hiệu ứng lắc: Lắc 2 cái rồi đứng im nghỉ một chút
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );

    _shakeAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(
          begin: 0.0,
          end: -0.025,
        ).chain(CurveTween(curve: Curves.easeOut)),
        weight: 2,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: -0.025,
          end: 0.04,
        ).chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 3,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 0.04,
          end: -0.025,
        ).chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 3,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: -0.025,
          end: 0.012,
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 2,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 0.012,
          end: 0.0,
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 2,
      ),
      TweenSequenceItem(
        tween: ConstantTween<double>(0.0),
        weight: 16,
      ), // pause to rest
    ]).animate(_shakeController);

    _bobAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(
          begin: 0.0,
          end: -0.035,
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 2,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: -0.035,
          end: 0.015,
        ).chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 3,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 0.015,
          end: -0.02,
        ).chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 3,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: -0.02,
          end: 0.0,
        ).chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 3,
      ),
      TweenSequenceItem(tween: ConstantTween<double>(0.0), weight: 17),
    ]).animate(_shakeController);

    _scaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(
          begin: 1.0,
          end: 1.035,
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 2,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 1.035,
          end: 0.985,
        ).chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 3,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 0.985,
          end: 1.015,
        ).chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 3,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 1.015,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 3,
      ),
      TweenSequenceItem(tween: ConstantTween<double>(1.0), weight: 17),
    ]).animate(_shakeController);

    if (!widget.isCompleted && !widget.isLocked) {
      _shakeController.repeat();
    }
  }

  @override
  void didUpdateWidget(MysteryBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.composition != null &&
        oldWidget.composition != widget.composition) {
      _configureComposition(widget.composition!);
    }
    // Nếu box vừa được hoàn thành, forward animation đến cuối
    if (!oldWidget.isCompleted && widget.isCompleted) {
      _shakeController.stop();
      _controller.forward();
    }
    // Nếu chuyển sang round mới (từ hoàn thành sang chưa hoàn thành), reset animation
    if (oldWidget.isCompleted && !widget.isCompleted) {
      _controller.reset();
      _shakeController.reset();
      if (!widget.isLocked) {
        _shakeController.repeat();
      }
    }
    // Nếu bị khóa sau đó, cũng ngưng lắc
    if (!oldWidget.isLocked && widget.isLocked) {
      _shakeController.stop();
    }
    // Chờ mở khoá — reset shared flag so boxes are interactive again
    if (oldWidget.isLocked && !widget.isLocked && !widget.isCompleted) {
      MysteryBox.anyBoxOpening = false;
      _shakeController.repeat();
    }
  }

  @override
  void dispose() {
    _shakeController.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _configureComposition(LottieComposition composition) {
    _controller.duration = composition.duration;
    final markerProgress =
        composition.markers.isNotEmpty
            ? composition.markers.first.start
            : _box2OpeningStartProgress;
    _openingStartProgress = markerProgress.clamp(0.0, 0.95).toDouble();
  }

  Duration _dialogDelay(Duration animationDuration) {
    final remainingDuration = animationDuration * (1 - _openingStartProgress);
    return remainingDuration * _dialogDelayProgress;
  }

  @override
  Widget build(BuildContext context) {
    scaler = ScreenScaler(context);
    final boxSize = widget.size ?? 132.0;
    final imageSize = boxSize * 0.55;

    return AnimatedOpacity(
      opacity: widget.isVisible ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOut,
      child: GestureDetector(
        onTap: () {
          // Shared static barrier: blocks ALL boxes if any one is opening
          if (MysteryBox.anyBoxOpening) return;
          if (widget.isCompleted || widget.isLocked) return;

          if (widget.isVisible && !_controller.isAnimating) {
            // Set IMMEDIATELY — all other box instances see this in their next onTap
            MysteryBox.anyBoxOpening = true;
            _shakeController.stop();
            _controller.forward(from: 0);
            SoundService.play('sounds/open-box-sound.mp3');
            final duration = _controller.duration ?? const Duration(seconds: 1);
            final delay = _dialogDelay(duration);
            Future.delayed(delay, () {
              if (mounted) {
                widget.onTap();
              }
            });
          }
        },
        child: SizedBox(
          width: scaler.w(boxSize),
          // Thêm chiều cao cho phần ảnh bên trên
          height: scaler.h(
            boxSize +
                (widget.isCompleted && (widget.imageUrl?.isNotEmpty ?? false)
                    ? imageSize * 0.6
                    : 0),
          ),
          child: Stack(
            alignment: Alignment.bottomCenter,
            clipBehavior: Clip.none,
            children: [
              // Hào quang lấp lánh đằng sau hộp quà khi mở
              AnimatedBuilder(
                animation: _controller,
                builder: (context, child) {
                  final progress = widget.isCompleted ? 1.0 : _controller.value;
                  if (!widget.isCompleted && progress < _openingStartProgress) {
                    return const SizedBox.shrink();
                  }
                  final lightOpacity =
                      widget.isCompleted
                          ? 1.0
                          : ((progress - _openingStartProgress) * 3)
                              .clamp(0.0, 1.0)
                              .toDouble();
                  // Tạo hiệu ứng tỏa sáng mượt mà từ lúc mở nắp
                  return Positioned(
                    bottom: scaler.h(-boxSize * 0.15),
                    child: Opacity(
                      opacity: lightOpacity,
                      child: Transform.scale(
                        scale: 2.0, // Phóng to hiệu ứng lớn hơn hộp
                        child: child,
                      ),
                    ),
                  );
                },
                child: SizedBox(
                  width: scaler.w(boxSize),
                  height: scaler.h(boxSize),
                  child: Lottie.asset(
                    'assets/animations/light_effect.json',
                    repeat: true,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              // Box animation
              AnimatedBuilder(
                animation: _shakeAnimation,
                builder: (context, child) {
                  return Transform.translate(
                    offset: Offset(0, scaler.h(boxSize * _bobAnimation.value)),
                    child: Transform.rotate(
                      angle: _shakeAnimation.value,
                      child: Transform.scale(
                        scale: _scaleAnimation.value,
                        child: child,
                      ),
                    ),
                  );
                },
                child: SizedBox(
                  width: scaler.w(boxSize),
                  height: scaler.h(boxSize),
                  child: Lottie.asset(
                    'assets/animations/box2_optimized.json',
                    controller: _controller,
                    onLoaded: (composition) {
                      _configureComposition(composition);
                    },
                    renderCache: RenderCache.drawingCommands,
                    repeat: false,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              // Ảnh item xuất hiện bên trên box khi completed
              if (widget.isCompleted && (widget.imageUrl?.isNotEmpty ?? false))
                Positioned(
                  bottom: scaler.h(boxSize * 0.38),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.0, end: 1.0),
                    duration: const Duration(milliseconds: 600),
                    curve: Curves.elasticOut,
                    builder: (context, value, child) {
                      return Transform.scale(
                        scale: value,
                        child: Opacity(
                          opacity: value.clamp(0.0, 1.0),
                          child: child,
                        ),
                      );
                    },
                    child: SizedBox(
                      width: scaler.w(imageSize),
                      height: scaler.h(imageSize),
                      child: CachedNetworkImage(
                        imageUrl: widget.imageUrl!,
                        fit: BoxFit.contain,
                        placeholder: (_, __) => const SizedBox.shrink(),
                        errorWidget: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
