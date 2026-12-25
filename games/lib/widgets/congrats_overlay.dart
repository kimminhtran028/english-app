import 'dart:math';
import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import '../core/constants/game_sound_constants.dart';
import '../utils/sound_service.dart';

class CongratsOverlay extends StatefulWidget {
  final Widget child;
  final VoidCallback? onAnimationComplete;
  final bool show;
  final bool playSound;
  final bool stopSoundOnDispose;
  final String? soundAssetPath;
  final String? pronunciationAudioUrl;
  final bool useSequence;
  final bool playComplimentAndYahoo;
  final bool playWinnerSound;

  const CongratsOverlay({
    super.key,
    required this.child,
    this.onAnimationComplete,
    this.show = false,
    this.playSound = true,
    this.stopSoundOnDispose = true,
    this.soundAssetPath,
    this.pronunciationAudioUrl,
    this.useSequence = true,
    this.playComplimentAndYahoo = true,
    this.playWinnerSound = true,
  });

  @override
  State<CongratsOverlay> createState() => _CongratsOverlayState();
}

class _CongratsOverlayState extends State<CongratsOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _isLottieLoaded = false;
  bool _animationCompleted = false;
  bool _soundCompleted = false;
  bool _callbackCalled = false;
  bool _showMascot = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
  }

  @override
  void didUpdateWidget(covariant CongratsOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (!oldWidget.show && widget.show) {
      if (widget.useSequence) {
        _playSequence();
      } else {
        if (_isLottieLoaded) {
          _playStandardAnimation();
        }
      }
    } else if (oldWidget.show && !widget.show) {
      setState(() {
        _showMascot = false;
      });
      _controller.reset();
    }
  }

  void _maybeCallComplete() {
    if (_animationCompleted && _soundCompleted && !_callbackCalled) {
      _callbackCalled = true;
      widget.onAnimationComplete?.call();
    }
  }

  Future<void> _playSequence() async {
    _animationCompleted = false;
    _soundCompleted = !widget.playSound;
    _callbackCalled = false;
    setState(() {
      _showMascot = false;
    });

    _controller.reset();

    if (widget.playSound) {
      if (widget.playWinnerSound) {
        // 1. Play standard correct game sound: winner-game-sound.mp3
        await SoundService.playAndWait('assets/sounds/winner-game-sound.mp3');

        if (!mounted || !widget.show) return;
      }

      // 2. Stop any running sounds, then read the selected correct answer.
      await SoundService.stopAll();
      if (widget.pronunciationAudioUrl != null &&
          widget.pronunciationAudioUrl!.isNotEmpty) {
        if (widget.pronunciationAudioUrl!.startsWith('http')) {
          await SoundService.playPromptUrlAndWait(
            widget.pronunciationAudioUrl!,
          );
        } else {
          await SoundService.playAndWait(widget.pronunciationAudioUrl!);
        }
      }

      if (!mounted || !widget.show) return;

      if (widget.playComplimentAndYahoo) {
        // 3. Wait 1 second
        await Future.delayed(const Duration(seconds: 1));

        if (!mounted || !widget.show) return;

        final compliments = GameSoundConstants.compliments;
        final randomIndex = Random().nextInt(compliments.length);
        await SoundService.playAndWait(compliments[randomIndex]);

        if (!mounted || !widget.show) return;
      }
    }

    if (widget.playComplimentAndYahoo) {
      // 5. Show Lottie mascot and play yahoo_flamingo_sound.mp3
      setState(() {
        _showMascot = true;
      });

      if (_isLottieLoaded) {
        _controller.forward();
      }

      if (widget.playSound) {
        final congratsSound =
            widget.soundAssetPath ?? 'assets/sounds/yahoo_flamingo_sound.mp3';
        SoundService.playAndWait(congratsSound).whenComplete(() {
          if (!mounted) return;
          _soundCompleted = true;
          _maybeCallComplete();
        });
      } else {
        _soundCompleted = true;
        _maybeCallComplete();
      }
    } else {
      _soundCompleted = true;
      _animationCompleted = true;
      _maybeCallComplete();
    }
  }

  void _playStandardAnimation() {
    _animationCompleted = false;
    _soundCompleted = !widget.playSound;
    _callbackCalled = false;
    setState(() {
      _showMascot = true;
    });

    _controller
      ..reset()
      ..forward();

    if (widget.playSound) {
      final soundPath =
          widget.soundAssetPath ?? 'assets/sounds/winner-game-sound.mp3';
      SoundService.stopPrompt();
      SoundService.playAndWait(soundPath).whenComplete(() {
        if (!mounted) return;
        _soundCompleted = true;
        _maybeCallComplete();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    if (widget.stopSoundOnDispose) {
      SoundService.stop();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mediaSize = MediaQuery.of(context).size;
    final congratsSize = mediaSize.width * 1.8;

    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        widget.child,
        Positioned(
          right: -100,
          bottom: mediaSize.width * 0.01,
          child: IgnorePointer(
            ignoring: true,
            child: Visibility(
              visible: widget.show && _showMascot,
              maintainState: true,
              child: SizedBox(
                width: congratsSize,
                height: congratsSize,
                child: Lottie.asset(
                  'assets/animations/congrats.json',
                  controller: _controller,
                  repeat: false,
                  fit: BoxFit.contain,
                  onLoaded: (composition) {
                    _controller.duration = composition.duration;
                    _isLottieLoaded = true;

                    if (widget.show) {
                      if (widget.useSequence) {
                        if (_showMascot) {
                          _controller.forward();
                        }
                      } else {
                        _playStandardAnimation();
                      }
                    }

                    _controller.addStatusListener((status) {
                      if (status == AnimationStatus.completed) {
                        _animationCompleted = true;
                        _maybeCallComplete();
                      }
                    });
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
