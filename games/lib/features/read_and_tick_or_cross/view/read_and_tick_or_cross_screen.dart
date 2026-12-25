import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mingo_games/web/net_image.dart';
import 'package:lottie/lottie.dart';

import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/utils/sound_service.dart';
import 'package:mingo_games/widgets/flamingo_overlay.dart';
import 'package:mingo_games/widgets/congrats_overlay.dart';
import 'package:mingo_games/widgets/custom_close_button.dart';
import 'package:mingo_games/widgets/mixins/flamingo_mix_mode_mixin.dart';

import '../bloc/read_and_tick_or_cross_bloc.dart';
import '../bloc/read_and_tick_or_cross_event.dart';
import '../bloc/read_and_tick_or_cross_state.dart';
import '../model/read_and_tick_or_cross_model.dart';

class ReadAndTickOrCrossScreen extends StatelessWidget {
  const ReadAndTickOrCrossScreen({
    super.key,
    this.gameData,
    this.onComplete,
    this.hideAppBar = false,
    this.isVisible = true,
    this.title,
  });

  final Map<String, dynamic>? gameData;
  final VoidCallback? onComplete;
  final bool hideAppBar;
  final bool isVisible;
  final String? title;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create:
          (context) =>
              ReadAndTickOrCrossBloc(gameData: gameData)..add(LoadGame()),
      child: _ReadAndTickOrCrossView(
        gameData: gameData,
        onComplete: onComplete,
        hideAppBar: hideAppBar,
        isVisible: isVisible,
        title: title,
      ),
    );
  }
}

class _ReadAndTickOrCrossView extends StatefulWidget {
  const _ReadAndTickOrCrossView({
    this.gameData,
    this.onComplete,
    this.hideAppBar = false,
    this.isVisible = true,
    this.title,
  });

  final Map<String, dynamic>? gameData;
  final VoidCallback? onComplete;
  final bool hideAppBar;
  final bool isVisible;
  final String? title;

  @override
  State<_ReadAndTickOrCrossView> createState() =>
      _ReadAndTickOrCrossViewState();
}

class _ReadAndTickOrCrossViewState extends State<_ReadAndTickOrCrossView>
    with
        FlamingoMixModeMixin<_ReadAndTickOrCrossView>,
        TickerProviderStateMixin {
  late ScreenScaler scaler;
  bool _showCongratsOverlay = false;

  late final AnimationController _shakeController;
  late final Animation<double> _shakeAnimation;

  late final AnimationController _strikeController;
  late final Animation<double> _strikeAnimation;

  late final AnimationController _wrongSlideController;
  late final Animation<double> _wrongSlideAnimation;

  late final AnimationController _slideUpController;
  late final Animation<double> _slideUpAnimation;

  String? _slideInText;
  bool _isSlidingWrong = false;
  bool _showCorrectLottie = false;

  final _imageKey = GlobalKey();
  final _textCardKey = GlobalKey();

  @override
  bool get isVisible => widget.isVisible;

  @override
  bool get isMixMode => widget.gameData != null;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    _shakeAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _shakeController, curve: Curves.elasticIn),
    );

    _strikeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    _strikeAnimation = CurvedAnimation(
      parent: _strikeController,
      curve: Curves.easeOut,
    );

    _wrongSlideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _wrongSlideAnimation = CurvedAnimation(
      parent: _wrongSlideController,
      curve: Curves.easeInOut,
    );

    _slideUpController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _slideUpAnimation = CurvedAnimation(
      parent: _slideUpController,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void didUpdateWidget(_ReadAndTickOrCrossView oldWidget) {
    super.didUpdateWidget(oldWidget);
    handleVisibilityChange(oldWidget.isVisible, widget.isVisible);
    if (oldWidget.isVisible && !widget.isVisible) {
      SoundService.stopAll();
    }
  }

  @override
  void dispose() {
    _shakeController.dispose();
    _strikeController.dispose();
    _wrongSlideController.dispose();
    _slideUpController.dispose();
    SoundService.stopAll();
    super.dispose();
  }

  Future<void> _runWrongRetry() async {
    if (!mounted) return;
    _shakeController.forward(from: 0);
    await Future.delayed(const Duration(milliseconds: 750));
    if (!mounted) return;
    context.read<ReadAndTickOrCrossBloc>().add(RetryQuestion());
  }

  Future<void> _runWrongSequence({
    required bool shake,
    required bool revealTrueAnswer,
    String? trueAnswerText,
  }) async {
    if (!mounted) return;
    if (shake) {
      _shakeController.forward(from: 0);
      await Future.delayed(const Duration(milliseconds: 750));
      if (!mounted) return;
    }

    if (revealTrueAnswer && trueAnswerText != null) {
      setState(() {
        _slideInText = trueAnswerText;
        _isSlidingWrong = true;
      });

      // 1. Strikethrough current (wrong) text
      await _strikeController.forward(from: 0);
      if (!mounted) return;
      await Future.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;

      // 2. Slide current text out to the left
      await _wrongSlideController.forward(from: 0);
      if (!mounted) return;

      // 3. Show lottie + ease in true answer from bottom.
      setState(() {
        _showCorrectLottie = true;
      });
      await _slideUpController.forward(from: 0);
      if (!mounted) return;
    }

    if (!mounted) return;
    _triggerCorrectAnimation();
  }

  void _triggerCorrectAnimation() {
    setState(() {
      _showCongratsOverlay = true;
    });
  }

  void _onAnswer(bool answer) {
    HapticFeedback.lightImpact();
    context.read<ReadAndTickOrCrossBloc>().add(SubmitAnswer(answer));
  }

  String? _currentPronunciationAudioUrl() {
    final state = context.read<ReadAndTickOrCrossBloc>().state;
    if (state is! ReadAndTickOrCrossLoaded) return null;
    final audio = state.currentItem.audio;
    return audio.isEmpty ? null : audio;
  }

  Widget _buildImage(String imageUrl) {
    if (imageUrl.isEmpty) {
      return Image.asset(
        'assets/images/word-scramble/rabit.png',
        fit: BoxFit.contain,
      );
    }
    if (imageUrl.startsWith('http://') || imageUrl.startsWith('https://')) {
      return CachedNetworkImage(
        imageUrl: imageUrl,
        fit: BoxFit.contain,
        placeholder:
            (context, url) => const Center(child: CircularProgressIndicator()),
        errorWidget:
            (context, url, error) => Image.asset(
              'assets/images/word-scramble/rabit.png',
              // fit: BoxFit.contain,
            ),
      );
    }
    return Image.asset(imageUrl, fit: BoxFit.contain);
  }

  Widget _buildTextCard(ReadAndTickOrCrossLoaded state) {
    final isWrong = state.answerStatus == AnswerStatus.wrong;
    final isCorrect = state.answerStatus == AnswerStatus.correct;

    // While the strike+slide-out is running, the displayed text is the
    // *wrong* word (true answer reveal flow) — color it red regardless of
    // the underlying bloc status.
    final showAsWrong = isWrong || _isSlidingWrong;

    final baseColor =
        showAsWrong
            ? const Color(0xFFD92D20)
            : isCorrect
            ? const Color(0xFF12B76A)
            : const Color(0xFF2E2E2E);

    final textStyle = TextStyle(
      fontSize: scaler.f(state.currentItem.text.length >= 4 ? 38 : 50),
      fontWeight: FontWeight.w600,
      color: baseColor,
    );

    return Stack(
      alignment: Alignment.center,
      children: [
        // Bottom SVG Background — static, never shakes/slides
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _slideUpController,
            builder: (context, _) {
              final revealing = _slideUpController.value > 0;
              final ColorFilter? filter;
              if (revealing || isCorrect) {
                filter = ColorFilter.mode(
                  const Color(0xFF26AD7B).withOpacity(0.2),
                  BlendMode.srcIn,
                );
              } else if (showAsWrong) {
                filter = ColorFilter.mode(
                  const Color(0xFFEC4A46).withOpacity(0.1),
                  BlendMode.srcIn,
                );
              } else {
                filter = null;
              }
              return SvgPicture.asset(
                'assets/images/bottom-read-tick-cross.svg',
                fit: BoxFit.fitWidth,
                colorFilter: filter,
              );
            },
          ),
        ),

        // Animated text layer — shakes on wrong, slides during wrong sequence
        Padding(
          padding: EdgeInsets.only(
            top: scaler.h(54),
            right: scaler.w(14),
            left: scaler.w(14),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final slideRange = constraints.maxWidth;
              final cardHeight = constraints.maxHeight;
              return AnimatedBuilder(
                animation: Listenable.merge([
                  _shakeAnimation,
                  _strikeAnimation,
                  _wrongSlideAnimation,
                  _slideUpAnimation,
                ]),
                builder: (context, _) {
                  final shakeOffset =
                      isWrong && !_isSlidingWrong
                          ? sin(_shakeAnimation.value * pi * 6) * 10.0
                          : 0.0;
                  final slideOutValue = _wrongSlideAnimation.value;
                  final outOffset =
                      _isSlidingWrong ? -slideOutValue * slideRange : 0.0;
                  final slideUpValue = _slideUpAnimation.value;
                  // Comes from bottom of card up to its centered resting place.
                  final upOffset = (1 - slideUpValue) * cardHeight;

                  return SizedBox(
                    width: slideRange,
                    height: cardHeight,
                    child: Stack(
                      alignment: Alignment.center,
                      clipBehavior: Clip.hardEdge,
                      fit: StackFit.expand,
                      children: [
                        Center(
                          child: Transform.translate(
                            offset: Offset(shakeOffset + outOffset, 0),
                            child: _StrikeThroughText(
                              text: state.currentItem.text,
                              style: textStyle,
                              progress: _strikeAnimation.value,
                              color: const Color(0xFFD92D20),
                            ),
                          ),
                        ),
                        if (_isSlidingWrong && _slideInText != null)
                          Center(
                            child: Opacity(
                              opacity: slideUpValue.clamp(0.0, 1.0),
                              child: Transform.translate(
                                offset: Offset(0, upOffset),
                                child: Text(
                                  _slideInText!,
                                  textAlign: TextAlign.center,
                                  style: textStyle.copyWith(
                                    color: const Color(0xFF12B76A),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),

        // Lottie correct animation overlay — appears with the slide-up
        if (_showCorrectLottie)
          Positioned.fill(
            child: IgnorePointer(
              child: Lottie.asset(
                'assets/animations/correct.json',
                fit: BoxFit.contain,
                repeat: false,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildAnswerButton({
    required String svgAsset,
    required bool value,
    required AnswerStatus answerStatus,
    required bool? userAnswer,
  }) {
    final isDisabled = answerStatus != AnswerStatus.none;
    final isSelected = userAnswer == value;
    final isCorrectAnswer = answerStatus == AnswerStatus.correct && isSelected;
    final isWrongAnswer = answerStatus == AnswerStatus.wrong && isSelected;

    Color borderColor = const Color(0xFFE5E7EB);
    if (isCorrectAnswer) {
      borderColor = const Color(0xFF3DC485);
    } else if (isWrongAnswer) {
      borderColor = const Color(0xFFE05348);
    }

    return GestureDetector(
      onTap: isDisabled ? null : () => _onAnswer(value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: scaler.w(140),
        height: scaler.w(120),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(scaler.r(16)),
          border: Border.all(color: borderColor, width: isSelected ? 3 : 1.5),
          boxShadow: const [
            BoxShadow(
              color: Color(0xffC2E6FE),
              blurRadius: 0,
              offset: Offset(0, -9),
            ),
          ],
        ),
        child: Center(
          child: AnimatedScale(
            scale: isSelected ? 1.1 : 1.0,
            duration: const Duration(milliseconds: 200),
            child: SvgPicture.asset(
              svgAsset,
              width: scaler.s(50),
              height: scaler.s(50),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    scaler = ScreenScaler(context);
    final isMixMode = widget.gameData != null;

    return CongratsOverlay(
      show: _showCongratsOverlay,
      pronunciationAudioUrl: _currentPronunciationAudioUrl(),
      onAnimationComplete: () {
        setState(() {
          _showCongratsOverlay = false;
          _isSlidingWrong = false;
          _slideInText = null;
          _showCorrectLottie = false;
        });
        _strikeController.value = 0;
        _wrongSlideController.value = 0;
        _slideUpController.value = 0;

        final bloc = context.read<ReadAndTickOrCrossBloc>();
        if (widget.onComplete != null) {
          SoundService.stopAll();
          widget.onComplete!();
        } else {
          bloc.add(NextQuestion());
        }
      },
      child: FlamingoOverlay(
        soundAssetPath: 'assets/sounds/read-and-tick-or-cross.mp3',
        show: showFlamingo,
        onAnimationComplete: handleFlamingoAnimationComplete,
        child: Scaffold(
          backgroundColor: Colors.white,
          appBar:
              widget.hideAppBar
                  ? null
                  : AppBar(
                    backgroundColor: Colors.white,
                    elevation: 0,
                    centerTitle: true,
                    leading: Padding(
                      padding: EdgeInsets.only(left: scaler.w(16)),
                      child: CustomCloseButton(
                        onPressed: () {
                          SoundService.stopAll();
                          Navigator.of(
                            context,
                            rootNavigator: true,
                          ).pushNamedAndRemoveUntil('/home', (route) => false);
                        },
                      ),
                    ),
                    title: Text(
                      widget.title ?? 'Read and Tick or Cross',
                      style: TextStyle(
                        fontSize: scaler.f(20),
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF2EABFB),
                      ),
                    ),
                  ),
          body: SafeArea(
            child: BlocConsumer<
              ReadAndTickOrCrossBloc,
              ReadAndTickOrCrossState
            >(
              listener: (context, state) {
                if (state is ReadAndTickOrCrossCompleted) {
                  if (widget.onComplete != null) {
                    widget.onComplete!();
                  } else {
                    Navigator.of(
                      context,
                    ).pushNamedAndRemoveUntil('/home', (route) => false);
                  }
                }

                if (state is ReadAndTickOrCrossLoaded) {
                  final shouldShowFlamingo =
                      isMixMode
                          ? !hasShownFlamingo
                          : (!hasShownFlamingo &&
                              state.currentIndex == 0 &&
                              state.answerStatus == AnswerStatus.none);

                  checkAndShowFlamingoOnLoad(shouldShow: shouldShowFlamingo);

                  final item = state.currentItem;
                  final shouldRevealTrueAnswer =
                      item.answer == false && item.trueAnswer != null;

                  if (state.answerStatus == AnswerStatus.correct) {
                    if (shouldRevealTrueAnswer && !_isSlidingWrong) {
                      _runWrongSequence(
                        shake: false,
                        revealTrueAnswer: true,
                        trueAnswerText: item.trueAnswer,
                      );
                    } else {
                      _triggerCorrectAnimation();
                    }
                  } else if (state.answerStatus == AnswerStatus.wrong) {
                    _runWrongRetry();
                  }
                }
              },
              builder: (context, state) {
                if (state is ReadAndTickOrCrossLoading ||
                    state is ReadAndTickOrCrossInitial) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (state is ReadAndTickOrCrossError) {
                  return Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: scaler.w(24)),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'No questions available',
                            style: TextStyle(
                              fontSize: scaler.f(18),
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF2E2E2E),
                            ),
                          ),
                          SizedBox(height: scaler.h(16)),
                          ElevatedButton(
                            onPressed:
                                () => context
                                    .read<ReadAndTickOrCrossBloc>()
                                    .add(LoadGame()),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2EABFB),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  scaler.r(24),
                                ),
                              ),
                            ),
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                if (state is! ReadAndTickOrCrossLoaded) {
                  return const SizedBox.shrink();
                }

                final item = state.currentItem;

                return Padding(
                  padding: EdgeInsets.fromLTRB(
                    scaler.w(0),
                    scaler.h(8),
                    scaler.w(0),
                    0,
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            scaler.w(0),
                            scaler.h(0),
                            scaler.w(0),
                            0,
                          ),
                          child: Column(
                            children: [
                              // Image container
                              SizedBox(height: scaler.h(8)),
                              Container(
                                key: _imageKey,
                                width: double.infinity,
                                height: 280,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(
                                    scaler.r(16),
                                  ),
                                ),
                                child: _buildImage(item.sample),
                              ),
                              SizedBox(height: scaler.h(28)),
                              // Text card — expands when revealing true answer
                              AnimatedSize(
                                duration: const Duration(milliseconds: 300),
                                curve: Curves.easeInOut,
                                child: SizedBox(
                                  key: _textCardKey,
                                  width: double.infinity,
                                  height: _isSlidingWrong ? 260 : 180,
                                  child: _buildTextCard(state),
                                ),
                              ),
                              SizedBox(
                                height: scaler.h(_isSlidingWrong ? 0 : 44),
                              ),
                              // Tick / Cross buttons
                              IgnorePointer(
                                ignoring:
                                    (showFlamingo &&
                                        !flamingoAnimationComplete) ||
                                    state.answerStatus ==
                                        AnswerStatus.correct ||
                                    _isSlidingWrong,
                                child: AnimatedOpacity(
                                  opacity:
                                      (showFlamingo &&
                                                  !flamingoAnimationComplete) ||
                                              state.answerStatus ==
                                                  AnswerStatus.correct ||
                                              _isSlidingWrong
                                          ? 0.0
                                          : 1.0,
                                  duration: const Duration(milliseconds: 300),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      _buildAnswerButton(
                                        svgAsset:
                                            'assets/images/button-check.svg',
                                        value: true,
                                        answerStatus: state.answerStatus,
                                        userAnswer: state.userAnswer,
                                      ),
                                      SizedBox(width: scaler.w(24)),
                                      _buildAnswerButton(
                                        svgAsset: 'assets/images/button-x.svg',
                                        value: false,
                                        answerStatus: state.answerStatus,
                                        userAnswer: state.userAnswer,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _StrikeThroughText extends StatelessWidget {
  const _StrikeThroughText({
    required this.text,
    required this.style,
    required this.progress,
    required this.color,
  });

  final String text;
  final TextStyle style;
  final double progress;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final child = Text(text, textAlign: TextAlign.center, style: style);
    if (progress <= 0) return child;
    // Resolve style the same way Text widget does internally, and grab
    // textScaler so the painter lays out text identically to the child.
    final resolvedStyle = DefaultTextStyle.of(context).style.merge(style);
    final textScaler = MediaQuery.textScalerOf(context);
    return CustomPaint(
      foregroundPainter: _StrikePainter(
        progress: progress,
        color: color,
        text: text,
        style: resolvedStyle,
        textScaler: textScaler,
      ),
      child: child,
    );
  }
}

class _StrikePainter extends CustomPainter {
  _StrikePainter({
    required this.progress,
    required this.color,
    required this.text,
    required this.style,
    required this.textScaler,
  });

  final double progress;
  final Color color;
  final String text;
  final TextStyle style;
  final TextScaler textScaler;

  @override
  void paint(Canvas canvas, Size size) {
    final textPainter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      textScaler: textScaler,
    )..layout(maxWidth: size.width);

    // Filter out trailing zero-width phantom lines that computeLineMetrics
    // sometimes appends.
    final lines =
        textPainter.computeLineMetrics().where((l) => l.width > 0.5).toList();

    final paint =
        Paint()
          ..color = color
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round;

    for (final line in lines) {
      final y = line.baseline - line.ascent * 0.3;
      final startX = line.left;
      final endX = line.left + line.width;
      canvas.drawLine(
        Offset(startX, y),
        Offset(startX + (endX - startX) * progress.clamp(0.0, 1.0), y),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StrikePainter old) =>
      old.progress != progress ||
      old.color != color ||
      old.text != text ||
      old.style != style ||
      old.textScaler != textScaler;
}
