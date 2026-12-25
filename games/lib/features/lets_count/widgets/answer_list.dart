import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../model/lets_count_model.dart';
import 'package:mingo_games/utils/screen_scaler.dart';

class AnswerList extends StatefulWidget {
  final CountQuestion question;
  final AnswerStatus answerStatus;
  final AnswerOption? selectedOption;
  final Function(int) onAnswerSelected;
  final bool shouldAutoPlay;

  const AnswerList({
    super.key,
    required this.question,
    required this.answerStatus,
    this.selectedOption,
    required this.onAnswerSelected,
    this.shouldAutoPlay = true,
  });

  @override
  State<AnswerList> createState() => _AnswerListState();
}

class _AnswerListState extends State<AnswerList>
    with SingleTickerProviderStateMixin {
  static const _scaleDuration = Duration(milliseconds: 480);
  static const _fadeDuration = Duration(milliseconds: 320);
  static const _staggerDelay = Duration(milliseconds: 120);
  static const _initialScale = 0.0;
  static const _selectedScale = 1.05;
  static const _selectionBounceDuration = Duration(milliseconds: 220);

  late List<bool> _visibleAnswers;
  late List<bool> _isBouncing;
  late AnimationController _shakeController;
  bool _hasPlayedAnimation = false;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _initialiseAnimations();
    if (widget.shouldAutoPlay) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _playSequentialAnimations(),
      );
    }
  }

  @override
  void dispose() {
    _shakeController.dispose();
    super.dispose();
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
      _shakeController.reset();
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

    if (oldWidget.answerStatus != widget.answerStatus &&
        widget.answerStatus == AnswerStatus.wrong &&
        widget.selectedOption != null) {
      _triggerShake();
    }
  }

  void _initialiseAnimations() {
    _visibleAnswers = List<bool>.filled(widget.question.answers.length, false);
    _isBouncing = List<bool>.filled(widget.question.answers.length, false);
  }

  Future<void> _playSequentialAnimations() async {
    if (_hasPlayedAnimation) return;
    if (!widget.shouldAutoPlay) return;
    _hasPlayedAnimation = true;

    for (var i = 0; i < _visibleAnswers.length; i++) {
      if (!mounted) return;
      if (!widget.shouldAutoPlay) return;
      await Future.delayed(_staggerDelay);
      if (!mounted) return;
      setState(() => _visibleAnswers[i] = true);
    }
  }

  Future<void> _startSelectionBounce(int index) async {
    if (index >= _isBouncing.length || index < 0) return;
    setState(() => _isBouncing[index] = true);
    await Future.delayed(_selectionBounceDuration);
    if (!mounted) return;
    setState(() => _isBouncing[index] = false);
  }

  void _triggerShake() {
    _shakeController.forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    final scaler = ScreenScaler(context);
    final isWrong = widget.answerStatus == AnswerStatus.wrong;
    final selectedIndex =
        widget.selectedOption != null
            ? widget.question.answers.indexOf(widget.selectedOption!)
            : -1;

    return IgnorePointer(
      ignoring:
          widget.answerStatus == AnswerStatus.wrong ||
          widget.answerStatus == AnswerStatus.correct,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: List.generate(widget.question.answers.length, (index) {
          final option = widget.question.answers[index];
          final isVisible =
              index < _visibleAnswers.length && _visibleAnswers[index];
          final isBouncing = index < _isBouncing.length && _isBouncing[index];
          final isSelected = widget.selectedOption == option;
          final isCorrect =
              widget.answerStatus == AnswerStatus.correct && option.isCorrect;

          return AnimatedBuilder(
            animation: _shakeController,
            builder: (context, child) {
              double shakeOffset = 0;
              if (isWrong && isSelected && index == selectedIndex) {
                shakeOffset = (shakeAnimation(_shakeController.value) * 10);
              }

              return Transform.translate(
                offset: Offset(shakeOffset, 0),
                child: child,
              );
            },
            child: AnimatedOpacity(
              duration: _fadeDuration,
              curve: Curves.easeOut,
              opacity: isVisible ? 1 : 0,
              child: AnimatedScale(
                duration: _scaleDuration,
                curve: Curves.elasticOut,
                scale:
                    isVisible
                        ? (isBouncing ? _selectedScale : 1.0)
                        : _initialScale,
                child: GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    widget.onAnswerSelected(index);
                  },
                  child: Container(
                    width: scaler.w(80),
                    height: scaler.w(80),
                    decoration: BoxDecoration(
                      color: isCorrect ? const Color(0xFF12B76A) : Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _getBorderColor(option, isSelected, isCorrect),
                        width: scaler.s(2.5),
                      ),
                      boxShadow: _getBoxShadows(
                        option,
                        isSelected,
                        isCorrect,
                        scaler,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        '${option.number}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: scaler.f(38),
                          fontWeight: FontWeight.w700,
                          color:
                              isCorrect
                                  ? Colors.white
                                  : const Color(0xFF2E2E2E),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  double shakeAnimation(double t) {
    if (t < 0.1) return -0.15;
    if (t < 0.2) return 0.15;
    if (t < 0.3) return -0.15;
    if (t < 0.4) return 0.15;
    if (t < 0.5) return -0.15;

    return 0;
  }

  List<BoxShadow> _getBoxShadows(
    AnswerOption option,
    bool isSelected,
    bool isCorrect,
    ScreenScaler scaler,
  ) {
    if (widget.answerStatus == AnswerStatus.playing) {
      return const [];
    }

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

    if (isCorrect) {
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

  Color _getBorderColor(AnswerOption option, bool isSelected, bool isCorrect) {
    if (widget.answerStatus == AnswerStatus.correct ||
        widget.answerStatus == AnswerStatus.wrong) {
      if (isSelected) {
        if (isCorrect) {
          return const Color(0xFF12B76A);
        } else {
          return const Color(0xFFE05348);
        }
      }
      return Colors.grey.shade300;
    }
    if (isSelected) {
      return const Color(0xFF2EABFB);
    }
    return Colors.grey.shade300;
  }
}
