import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mingo_games/web/net_image.dart';
import '../model/match_the_shadow_model.dart';
import 'package:mingo_games/utils/screen_scaler.dart';

class ShadowOptionsList extends StatefulWidget {
  final WordQuestion question;
  final AnswerStatus answerStatus;
  final AnswerOption? selectedOption;
  final Function(int) onAnswerSelected;
  final VoidCallback? onRevealComplete;
  final bool shouldAutoPlay;

  const ShadowOptionsList({
    super.key,
    required this.question,
    required this.answerStatus,
    this.selectedOption,
    required this.onAnswerSelected,
    this.onRevealComplete,
    this.shouldAutoPlay = true,
  });

  @override
  State<ShadowOptionsList> createState() => _ShadowOptionsListState();
}

class _ShadowOptionsListState extends State<ShadowOptionsList> {
  static const _scaleDuration = Duration(milliseconds: 620);
  static const _fadeDuration = Duration(milliseconds: 420);
  static const _staggerDelay = Duration(milliseconds: 120);
  static const _postSoundDelay = Duration(milliseconds: 40);
  static const _soundTimeout = Duration(milliseconds: 50);
  static const _initialScale = 0.85;
  static const _selectedScale = 1.04;
  static const _selectionBounceDuration = Duration(milliseconds: 200);
  static const _revealSoundAsset = 'sounds/drop-answer.mp3';

  late List<bool> _visibleAnswers;
  late List<bool> _isBouncing;
  late final AudioPlayer _revealPlayer;
  late final Future<void> _audioReady;
  bool _hasPlayedAnimation = false;

  @override
  void initState() {
    super.initState();
    _revealPlayer = AudioPlayer();
    _audioReady = _configureRevealPlayer();
    _initialiseAnimations();
    if (widget.shouldAutoPlay) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _playSequentialAnimations(),
      );
    }
  }

  @override
  void didUpdateWidget(covariant ShadowOptionsList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.question != widget.question) {
      _initialiseAnimations();
      _hasPlayedAnimation = false;
      if (widget.shouldAutoPlay) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _playSequentialAnimations(),
        );
      }
      return;
    }

    // Trigger animation when shouldAutoPlay changes from false to true
    if (!oldWidget.shouldAutoPlay &&
        widget.shouldAutoPlay &&
        !_hasPlayedAnimation) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _playSequentialAnimations(),
      );
    }

    if (oldWidget.selectedOption != widget.selectedOption &&
        widget.selectedOption != null) {
      final index = widget.question.answers.indexOf(widget.selectedOption!);
      if (index != -1) {
        _startSelectionBounce(index);
      }
    }
  }

  void _initialiseAnimations() {
    _visibleAnswers = List<bool>.filled(widget.question.answers.length, false);
    _isBouncing = List<bool>.filled(widget.question.answers.length, false);
  }

  Future<void> _configureRevealPlayer() async {
    await _revealPlayer.setPlayerMode(PlayerMode.lowLatency);
    await _revealPlayer.setReleaseMode(ReleaseMode.stop);
  }

  Future<void> _playRevealSound() async {
    if (!mounted) return;
    StreamSubscription<void>? completionSub;
    try {
      await _audioReady;
      if (!mounted) return;
      final completer = Completer<void>();
      completionSub = _revealPlayer.onPlayerComplete.listen((_) {
        if (!completer.isCompleted) {
          completer.complete();
        }
      });
      if (!mounted) {
        await completionSub.cancel();
        return;
      }
      await _revealPlayer.stop();
      if (!mounted) {
        await completionSub.cancel();
        return;
      }
      await _revealPlayer.play(AssetSource(_revealSoundAsset));
      await completer.future.timeout(_soundTimeout);
    } catch (_) {
      // Ignore errors when widget is disposed or player is disposed
      await Future.delayed(_soundTimeout);
    } finally {
      if (completionSub != null) {
        await completionSub.cancel();
      }
    }
  }

  Future<void> _playSequentialAnimations() async {
    if (_hasPlayedAnimation) return;
    if (!widget.shouldAutoPlay) return;
    _hasPlayedAnimation = true;

    // Delay 1 second before starting option tile animations
    await Future.delayed(const Duration(seconds: 1));
    if (!mounted) return;
    if (!widget.shouldAutoPlay) return;

    for (var i = 0; i < _visibleAnswers.length; i++) {
      if (!mounted) return;
      if (!widget.shouldAutoPlay) return;
      setState(() => _visibleAnswers[i] = true);
      await _playRevealSound();
      if (!mounted) return;
      await Future.delayed(_staggerDelay + _postSoundDelay);
    }
    widget.onRevealComplete?.call();
  }

  Future<void> _startSelectionBounce(int index) async {
    if (index >= _isBouncing.length || index < 0) return;
    setState(() => _isBouncing[index] = true);
    await Future.delayed(_selectionBounceDuration);
    if (!mounted) return;
    setState(() => _isBouncing[index] = false);
  }

  @override
  Widget build(BuildContext context) {
    final options = widget.question.answers;
    return IgnorePointer(
      ignoring: widget.answerStatus != AnswerStatus.playing,
      child: Column(
        mainAxisAlignment:
            options.length == 3
                ? MainAxisAlignment.spaceBetween
                : MainAxisAlignment.spaceAround,
        mainAxisSize: MainAxisSize.max,
        children: List.generate(options.length, (index) {
          final isVisible =
              index < _visibleAnswers.length && _visibleAnswers[index];
          final isBouncing = index < _isBouncing.length && _isBouncing[index];
          return AnimatedOpacity(
            duration: _fadeDuration,
            curve: Curves.easeOut,
            opacity: isVisible ? 1 : 0,
            child: AnimatedScale(
              duration: _scaleDuration,
              curve: Curves.elasticOut,
              scale:
                  isVisible ? (isBouncing ? _selectedScale : 1) : _initialScale,
              child: _OptionTile(
                option: options[index],
                answerStatus: widget.answerStatus,
                isSelected: widget.selectedOption == options[index],
                onTap: () => widget.onAnswerSelected(index),
              ),
            ),
          );
        }),
      ),
    );
  }

  @override
  void dispose() {
    // Stop and dispose audio player safely
    try {
      _revealPlayer.stop();
    } catch (_) {
      // Ignore errors if player is already disposed
    }
    try {
      _revealPlayer.dispose();
    } catch (_) {
      // Ignore errors if player is already disposed
    }
    super.dispose();
  }
}

class _OptionTile extends StatelessWidget {
  final AnswerOption option;
  final AnswerStatus answerStatus;
  final bool isSelected;
  final VoidCallback onTap;

  const _OptionTile({
    required this.option,
    required this.answerStatus,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scaler = ScreenScaler(context);
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: scaler.h(160),
        width: scaler.w(160),
        padding: EdgeInsets.all(scaler.s(12)),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(scaler.r(12)),
          border: Border.all(
            color: _getBorderColor(),
            width: _getBorderWidth(scaler),
          ),
          boxShadow: _getBoxShadows(scaler),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(scaler.r(12)),
          child: AspectRatio(aspectRatio: 1, child: _buildImage()),
        ),
      ),
    );
  }

  Widget _buildImage() {
    final path = option.imagePath;
    if (path.startsWith('http')) {
      return CachedNetworkImage(
        imageUrl: path,
        fit: BoxFit.contain,
        errorWidget:
            (context, url, error) =>
                const Icon(Icons.error, color: Colors.orange),
      );
    }
    return Image.asset(
      path,
      fit: BoxFit.contain,
      errorBuilder:
          (context, error, stackTrace) =>
              const Icon(Icons.error, color: Colors.orange),
    );
  }

  List<BoxShadow> _getBoxShadows(ScreenScaler scaler) {
    if (answerStatus == AnswerStatus.playing) {
      return [
        BoxShadow(
          color: const Color(0xFF0098FA).withValues(alpha: 0.2),
          blurRadius: scaler.s(0),
          offset: Offset(0, scaler.h(5)),
        ),
      ];
    }
    if (answerStatus == AnswerStatus.wrong && isSelected) {
      return [
        BoxShadow(
          color: const Color(0xFFE05348).withValues(alpha: 0.25),
          blurRadius: scaler.s(14),
          offset: Offset(0, scaler.h(4)),
        ),
      ];
    }
    if (answerStatus == AnswerStatus.correct &&
        option.isCorrect &&
        isSelected) {
      return [
        BoxShadow(
          color: const Color(0xFF12B76A).withValues(alpha: 0.25),
          blurRadius: scaler.s(14),
          offset: Offset(0, scaler.h(4)),
        ),
      ];
    }
    return [
      BoxShadow(
        color: const Color(0xFF0098FA).withValues(alpha: 0.36),
        blurRadius: scaler.s(2),
        offset: Offset(0, scaler.h(4)),
      ),
    ];
  }

  Color _getBorderColor() {
    if (answerStatus == AnswerStatus.correct) {
      if (option.isCorrect && isSelected) {
        return const Color(0xFF12B76A);
      }
      if (isSelected) {
        return const Color(0xFFE05348);
      }
      return Colors.grey.shade300;
    }
    if (answerStatus == AnswerStatus.wrong) {
      return isSelected ? const Color(0xFFE05348) : Colors.grey.shade300;
    }
    return isSelected ? const Color(0xFF2EABFB) : Colors.grey.shade200;
  }

  double _getBorderWidth(ScreenScaler scaler) {
    final baseWidth = scaler.s(1.6);
    final selectedWidth = scaler.s(3);

    if (isSelected) {
      return selectedWidth;
    }
    return baseWidth;
  }
}
