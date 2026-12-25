import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lottie/lottie.dart';
import '../model/spot_the_difference_model.dart';
import 'package:mingo_games/utils/screen_scaler.dart';

class AnswerGrid extends StatefulWidget {
  final WordQuestion question;
  final AnswerStatus answerStatus;
  final AnswerOption? selectedOption;
  final Function(int) onAnswerSelected;
  final VoidCallback? onRevealComplete;
  final bool isVisible;

  const AnswerGrid({
    super.key,
    required this.question,
    required this.answerStatus,
    this.selectedOption,
    required this.onAnswerSelected,
    this.onRevealComplete,
    this.isVisible = true,
  });

  @override
  State<AnswerGrid> createState() => _AnswerGridState();
}

class _AnswerGridState extends State<AnswerGrid> {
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
    if (widget.isVisible) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _playSequentialAnimations(),
      );
    }
  }

  @override
  void didUpdateWidget(covariant AnswerGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.question != widget.question) {
      _initialiseAnimations();
      _hasPlayedAnimation = false;
      if (widget.isVisible) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _playSequentialAnimations(),
        );
      }
      return;
    }

    if (!oldWidget.isVisible && widget.isVisible && !_hasPlayedAnimation) {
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
    try {
      await _revealPlayer.setPlayerMode(PlayerMode.lowLatency);
      await _revealPlayer.setReleaseMode(ReleaseMode.stop);
    } catch (e) {
      debugPrint('Error configuring reveal player: $e');
    }
  }

  Future<void> _playRevealSound() async {
    if (!widget.isVisible) return;

    StreamSubscription<void>? completionSub;
    try {
      await _audioReady;
      final completer = Completer<void>();
      completionSub = _revealPlayer.onPlayerComplete.listen((_) {
        if (!completer.isCompleted) completer.complete();
      });
      await _revealPlayer.stop();
      await _revealPlayer.play(AssetSource(_revealSoundAsset));
      await completer.future.timeout(_soundTimeout);
    } catch (e) {
      await Future.delayed(_soundTimeout);
    } finally {
      await completionSub?.cancel();
    }
  }

  Future<void> _playSequentialAnimations() async {
    if (_hasPlayedAnimation) return;
    if (!widget.isVisible) return;
    _hasPlayedAnimation = true;

    for (var i = 0; i < _visibleAnswers.length; i++) {
      if (!mounted) return;
      if (!widget.isVisible) return;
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

  Color _getBoxBackground(AnswerOption option) {
    if (widget.selectedOption == option) {
      if (widget.answerStatus == AnswerStatus.correct && option.isCorrect) {
        return const Color(0xFFE7F8F0);
      }
      if (widget.answerStatus == AnswerStatus.wrong && !option.isCorrect) {
        return const Color(0xFFEBEAE9);
      }
    }
    return Colors.white;
  }

  Color _getTextColor(AnswerOption option) {
    return const Color(0xFF1A1A1A);
  }

  Color _getBorderColor(AnswerOption option) {
    if (widget.selectedOption == option) {
      if (widget.answerStatus == AnswerStatus.correct && option.isCorrect) {
        return const Color(0xFF3DC485);
      }
      if (widget.answerStatus == AnswerStatus.wrong && !option.isCorrect) {
        return const Color(0xFFE05348);
      }
      // Selected but not yet answered
      return const Color(0xFF5EBEFC);
    }
    // Default idle border
    return const Color(0xFFE6F5FF);
  }

  double _getBorderWidth(AnswerOption option) {
    if (widget.selectedOption == option) {
      if (widget.answerStatus == AnswerStatus.correct ||
          widget.answerStatus == AnswerStatus.wrong) {
        return 4;
      }
    }

    return 12;
  }

  Widget _buildItem(int index, ScreenScaler scaler, {double? fixedHeight}) {
    final option = widget.question.answers[index];
    final isVisible = index < _visibleAnswers.length && _visibleAnswers[index];
    final isBouncing = index < _isBouncing.length && _isBouncing[index];
    final isCorrectSelected =
        widget.selectedOption == option &&
        widget.answerStatus == AnswerStatus.correct &&
        option.isCorrect;

    return AnimatedOpacity(
      duration: _fadeDuration,
      curve: Curves.easeOut,
      opacity: isVisible ? 1 : 0,
      child: AnimatedScale(
        duration: _scaleDuration,
        curve: Curves.elasticOut,
        scale: isVisible ? (isBouncing ? _selectedScale : 1) : _initialScale,
        child: GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            widget.onAnswerSelected(index);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: fixedHeight,
            decoration: BoxDecoration(
              color: _getBoxBackground(option),
              borderRadius: BorderRadius.circular(scaler.r(24)),
              border: Border.all(
                color: _getBorderColor(option),
                width: _getBorderWidth(option),
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFA8D8F0).withValues(alpha: 0.6),
                  blurRadius: 0,
                  spreadRadius: 0,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: scaler.w(16),
                      vertical: scaler.h(16),
                    ),
                    child: Text(
                      option.text,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: scaler.f(104),
                        fontWeight: FontWeight.bold,
                        color: _getTextColor(option),
                        height: -0.1,
                      ),
                    ),
                  ),
                ),
                if (isCorrectSelected)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(scaler.r(24)),
                        child: Lottie.asset(
                          'assets/animations/correct.json',
                          repeat: false,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scaler = ScreenScaler(context);
    final count = widget.question.answers.length;

    if (count == 3) {
      return IgnorePointer(
        ignoring: widget.answerStatus == AnswerStatus.wrong,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final spacing = scaler.s(12);
            final itemWidth = (constraints.maxWidth - spacing) / 2;
            final itemHeight = itemWidth * 0.9;

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: itemWidth,
                      child: _buildItem(0, scaler, fixedHeight: itemHeight),
                    ),
                    SizedBox(width: spacing),
                    SizedBox(
                      width: itemWidth,
                      child: _buildItem(1, scaler, fixedHeight: itemHeight),
                    ),
                  ],
                ),
                SizedBox(height: spacing),
                SizedBox(
                  width: double.infinity,
                  child: _buildItem(2, scaler, fixedHeight: itemHeight),
                ),
              ],
            );
          },
        ),
      );
    }

    // 4+ options: 2x2 grid
    return IgnorePointer(
      ignoring: widget.answerStatus == AnswerStatus.wrong,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final spacing = scaler.s(12);
          final itemWidth = (constraints.maxWidth - spacing) / 2;
          final itemHeight = itemWidth * 0.9;
          final rows = (count / 2).ceil();

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int row = 0; row < rows; row++) ...[
                if (row > 0) SizedBox(height: spacing),
                Row(
                  children: [
                    for (int col = 0; col < 2; col++) ...[
                      if (col > 0) SizedBox(width: spacing),
                      () {
                        final idx = row * 2 + col;
                        if (idx >= count) {
                          return SizedBox(width: itemWidth, height: itemHeight);
                        }
                        return SizedBox(
                          width: itemWidth,
                          child: _buildItem(
                            idx,
                            scaler,
                            fixedHeight: itemHeight,
                          ),
                        );
                      }(),
                    ],
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _revealPlayer.dispose();
    super.dispose();
  }
}
