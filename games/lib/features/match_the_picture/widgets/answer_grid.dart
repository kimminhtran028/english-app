import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mingo_games/web/net_image.dart';
import '../model/match_the_picture_model.dart';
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

    // Trigger animation when isVisible changes from false to true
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
        if (!completer.isCompleted) {
          completer.complete();
        }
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

  Widget _buildItem(int index, ScreenScaler scaler) {
    final option = widget.question.answers[index];
    final isVisible = index < _visibleAnswers.length && _visibleAnswers[index];
    final isBouncing = index < _isBouncing.length && _isBouncing[index];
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
          child: Container(
            padding: scaler.pa(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(scaler.r(32)),
              border: Border.all(
                color: _getBorderColor(option),
                width: _getBorderWidth(option, scaler),
              ),
              boxShadow: _getBoxShadows(option, scaler),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(scaler.r(24)),
              child: CachedNetworkImage(
                imageUrl: option.imagePath,
                fit: BoxFit.cover,
                errorWidget:
                    (context, url, error) =>
                        const Icon(Icons.error, color: Colors.orange),
              ),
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
        child: Padding(
          padding: scaler.pa(20),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final spacing = scaler.s(20);
              final itemSize = (constraints.maxWidth - spacing) / 2;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: itemSize,
                        height: itemSize,
                        child: _buildItem(0, scaler),
                      ),
                      SizedBox(width: spacing),
                      SizedBox(
                        width: itemSize,
                        height: itemSize,
                        child: _buildItem(1, scaler),
                      ),
                    ],
                  ),
                  SizedBox(height: spacing),
                  SizedBox(
                    width: itemSize,
                    height: itemSize,
                    child: _buildItem(2, scaler),
                  ),
                ],
              );
            },
          ),
        ),
      );
    }

    return IgnorePointer(
      ignoring: widget.answerStatus == AnswerStatus.wrong,
      child: GridView.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: scaler.s(20),
          crossAxisSpacing: scaler.s(20),
          childAspectRatio: 1,
        ),
        itemCount: count,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: scaler.pa(20),
        itemBuilder: (context, index) => _buildItem(index, scaler),
      ),
    );
  }

  List<BoxShadow> _getBoxShadows(AnswerOption option, ScreenScaler scaler) {
    final bool isSelected = widget.selectedOption == option;
    // Remove shadow before selection
    if (widget.answerStatus == AnswerStatus.playing) {
      return const [];
    }
    // Show red shadow only on wrongly selected tile
    if (widget.answerStatus == AnswerStatus.wrong && isSelected) {
      return [
        BoxShadow(
          color: const Color(0xFFE05348).withValues(alpha: 0.35),
          blurRadius: scaler.s(10),
          spreadRadius: scaler.s(1),
          offset: Offset(0, scaler.h(2)),
        ),
      ];
    }
    // Optional: subtle green shadow on correct selected tile
    if (widget.answerStatus == AnswerStatus.correct &&
        isSelected &&
        option.isCorrect) {
      return [
        BoxShadow(
          color: const Color(0xFF12B76A).withValues(alpha: 0.25),
          blurRadius: scaler.s(10),
          spreadRadius: scaler.s(1),
          offset: Offset(0, scaler.h(2)),
        ),
      ];
    }
    return const [];
  }

  Color _getBorderColor(AnswerOption option) {
    if (widget.answerStatus == AnswerStatus.correct ||
        widget.answerStatus == AnswerStatus.wrong) {
      if (widget.selectedOption == option) {
        if (option.isCorrect) {
          return const Color(0xFF12B76A);
        } else {
          return const Color(0xFFE05348);
        }
      }
    }
    return Colors.grey.shade300;
  }

  double _getBorderWidth(AnswerOption option, ScreenScaler scaler) {
    if ((widget.answerStatus == AnswerStatus.correct ||
            widget.answerStatus == AnswerStatus.wrong) &&
        widget.selectedOption == option) {
      return scaler.s(4);
    }
    return scaler.s(2);
  }

  @override
  void dispose() {
    _revealPlayer.dispose();
    super.dispose();
  }
}
