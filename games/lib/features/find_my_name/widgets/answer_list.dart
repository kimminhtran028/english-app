import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lottie/lottie.dart';
import '../model/find_my_name_model.dart';
import 'package:mingo_games/utils/screen_scaler.dart';

class AnswerList extends StatefulWidget {
  final WordQuestion question;
  final AnswerStatus answerStatus;
  final AnswerOption? selectedOption;
  final Function(int) onAnswerSelected;
  final VoidCallback? onRevealComplete;
  final bool shouldAutoPlay;

  const AnswerList({
    super.key,
    required this.question,
    required this.answerStatus,
    this.selectedOption,
    required this.onAnswerSelected,
    this.onRevealComplete,
    this.shouldAutoPlay = true,
  });

  @override
  State<AnswerList> createState() => _AnswerListState();
}

class _AnswerListState extends State<AnswerList> {
  static const _scaleDuration = Duration(milliseconds: 620);
  static const _fadeDuration = Duration(milliseconds: 420);
  static const _staggerDelay = Duration(milliseconds: 120);
  static const _postSoundDelay = Duration(milliseconds: 40);
  static const _soundTimeout = Duration(milliseconds: 50);
  static const _initialScale = 0.85;
  static const _selectedScale = 1.02;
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
  void didUpdateWidget(covariant AnswerList oldWidget) {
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
    StreamSubscription<void>? completionSub;
    try {
      await _audioReady;
      final completer = Completer<void>();
      completionSub = _revealPlayer.onPlayerComplete.listen((_) {
        if (!completer.isCompleted) {
          completer.complete();
        }
      });
      await _revealPlayer.stop();
      await _revealPlayer.play(AssetSource(_revealSoundAsset));
      await completer.future.timeout(_soundTimeout);
    } catch (_) {
      await Future.delayed(_soundTimeout);
    } finally {
      await completionSub?.cancel();
    }
  }

  Future<void> _playSequentialAnimations() async {
    if (_hasPlayedAnimation) return;
    if (!widget.shouldAutoPlay) return;
    _hasPlayedAnimation = true;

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
    final scaler = ScreenScaler(context);
    return IgnorePointer(
      ignoring: widget.answerStatus == AnswerStatus.wrong,
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: scaler.pa(12),
        itemCount: widget.question.answers.length,
        separatorBuilder: (context, index) => SizedBox(height: scaler.h(18)),
        itemBuilder: (context, index) {
          final option = widget.question.answers[index];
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
              child: GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  widget.onAnswerSelected(index);
                },
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: scaler.w(10),
                        vertical: scaler.h(8),
                      ),
                      decoration: BoxDecoration(
                        color: _getBackgroundColor(option),
                        borderRadius: BorderRadius.circular(scaler.r(50)),
                        border: Border.all(
                          color: Colors.transparent,
                          width: _getBorderWidth(option, scaler),
                        ),
                        boxShadow: _getBoxShadows(option, scaler),
                      ),
                      child: Center(
                        child: Text(
                          option.text,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: scaler.f(32),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    if (widget.answerStatus == AnswerStatus.correct &&
                        widget.selectedOption == option &&
                        option.isCorrect)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(scaler.r(50)),
                            child: ColorFiltered(
                              colorFilter: const ColorFilter.mode(
                                Colors.white,
                                BlendMode.srcIn,
                              ),
                              child: Lottie.asset(
                                'assets/animations/correct.json',
                                fit: BoxFit.cover,
                                repeat: true,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  List<BoxShadow> _getBoxShadows(AnswerOption option, ScreenScaler scaler) {
    final bool isSelected = widget.selectedOption == option;

    if (widget.answerStatus == AnswerStatus.wrong && isSelected) {
      return [
        BoxShadow(
          color: Colors.transparent,
          blurRadius: scaler.s(2),
          offset: Offset(0, scaler.h(4)),
        ),
      ];
    }

    return [
      BoxShadow(
        color: const Color(0x290098FA),
        blurRadius: scaler.s(2),
        offset: Offset(0, scaler.h(4)),
      ),
    ];
  }

  Color _getTextColor(AnswerOption option) {
    final bool isSelected = widget.selectedOption == option;

    if (widget.answerStatus == AnswerStatus.correct &&
        isSelected &&
        option.isCorrect) {
      return const Color(0xFF3DC485);
    }

    if (widget.answerStatus == AnswerStatus.wrong && isSelected) {
      return const Color(0xFFD92D20);
    }

    return Colors.white;
  }

  Color _getBackgroundColor(AnswerOption option) {
    final bool isSelected = widget.selectedOption == option;

    if (widget.answerStatus == AnswerStatus.correct &&
        isSelected &&
        option.isCorrect) {
      return const Color(0xFF3DC485);
    }

    if (widget.answerStatus == AnswerStatus.wrong && isSelected) {
      return const Color(0xFFD92D20);
    }

    return const Color(0xFF2EABFB);
  }

  Color _getBorderColor(AnswerOption option) {
    if (widget.answerStatus == AnswerStatus.correct ||
        widget.answerStatus == AnswerStatus.wrong) {
      if (widget.selectedOption == option) {
        return option.isCorrect
            ? const Color(0xFF12B76A)
            : const Color(0xFFE05348);
      }
    }
    return Colors.black.withValues(alpha: 0.05);
  }

  double _getBorderWidth(AnswerOption option, ScreenScaler scaler) {
    return scaler.s(3);
  }

  @override
  void dispose() {
    _revealPlayer.dispose();
    super.dispose();
  }
}
