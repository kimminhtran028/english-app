import 'dart:math';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/features/say_this_or_that/bloc/say_this_or_that_bloc.dart';
import 'package:mingo_games/features/say_this_or_that/bloc/say_this_or_that_event.dart';
import 'package:mingo_games/features/say_this_or_that/bloc/say_this_or_that_state.dart';
import 'package:mingo_games/features/say_this_or_that/model/say_this_or_that_model.dart';
import 'package:mingo_games/core/constants/game_sound_constants.dart';
import 'package:mingo_games/utils/sound_service.dart';
import 'package:mingo_games/utils/speech_feedback_helper.dart';
import 'package:mingo_games/features/mix_mode/models/mix_mode_score_result.dart';
import 'package:mingo_games/widgets/flamingo_overlay.dart';
import 'package:mingo_games/widgets/mixins/flamingo_mix_mode_mixin.dart';
import 'package:mingo_games/widgets/custom_close_button.dart';
import 'package:mingo_games/widgets/speech_score_screen.dart';
import 'package:mingo_games/widgets/custom_loading_indicator.dart';
import 'package:mingo_games/widgets/voice_visualizer.dart';

/// Dashed rounded-rect border for the top prompt card.
class _DashedBorderPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final BorderRadius borderRadius;

  const _DashedBorderPainter({
    required this.color,
    required this.strokeWidth,
    required this.borderRadius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final rect = Rect.fromLTWH(
      strokeWidth / 2,
      strokeWidth / 2,
      size.width - strokeWidth,
      size.height - strokeWidth,
    );
    final resolvedRadius = borderRadius.resolve(TextDirection.ltr);
    final path = Path()..addRRect(resolvedRadius.toRRect(rect));

    const dashLength = 8.0;
    const gapLength = 5.0;

    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        canvas.drawPath(
          metric.extractPath(distance, distance + dashLength),
          paint,
        );
        distance += dashLength + gapLength;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) =>
      old.color != color ||
      old.strokeWidth != strokeWidth ||
      old.borderRadius != borderRadius;
}

/// Dashed circular border around the object image.
class _DashedCirclePainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  const _DashedCirclePainter({required this.color, required this.strokeWidth});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final rect = Rect.fromLTWH(
      strokeWidth / 2,
      strokeWidth / 2,
      size.width - strokeWidth,
      size.height - strokeWidth,
    );
    final path = Path()..addOval(rect);

    const dashLength = 6.0;
    const gapLength = 4.0;
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        canvas.drawPath(
          metric.extractPath(distance, distance + dashLength),
          paint,
        );
        distance += dashLength + gapLength;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedCirclePainter old) =>
      old.color != color || old.strokeWidth != strokeWidth;
}

class SayThisOrThatScreen extends StatelessWidget {
  const SayThisOrThatScreen({
    super.key,
    this.hideAppBar = false,
    this.gameData,
    this.onComplete,
    this.onScoreResult,
    this.isVisible = true,
    this.title,
  });

  final bool hideAppBar;
  final Map<String, dynamic>? gameData;
  final VoidCallback? onComplete;
  final ValueChanged<MixModeScoreResult>? onScoreResult;
  final bool isVisible;
  final String? title;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) =>
          SayThisOrThatBloc(gameData: gameData)
            ..add(LoadSayThisOrThat(gameData: gameData)),
      child: _SayThisOrThatView(
        hideAppBar: hideAppBar,
        gameData: gameData,
        onComplete: onComplete,
        onScoreResult: onScoreResult,
        isVisible: isVisible,
        title: title,
      ),
    );
  }
}

class _SayThisOrThatView extends StatefulWidget {
  const _SayThisOrThatView({
    required this.hideAppBar,
    this.gameData,
    this.onComplete,
    this.onScoreResult,
    required this.isVisible,
    this.title,
  });

  final bool hideAppBar;
  final Map<String, dynamic>? gameData;
  final VoidCallback? onComplete;
  final ValueChanged<MixModeScoreResult>? onScoreResult;
  final bool isVisible;
  final String? title;

  @override
  State<_SayThisOrThatView> createState() => _SayThisOrThatViewState();
}

class _SayThisOrThatViewState extends State<_SayThisOrThatView>
    with FlamingoMixModeMixin<_SayThisOrThatView> {
  late ScreenScaler scaler;

  static const String _introSoundPath = 'assets/sounds/say-this-or-that.mp3';

  bool _isMicPressed = false;
  bool _isHandlingCorrect = false;
  int _lastSpokenIndex = -1;

  @override
  bool get isVisible => widget.isVisible;

  @override
  bool get isMixMode => widget.gameData != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = context.read<SayThisOrThatBloc>().state;
      if (state is SayThisOrThatLoaded) {
        _maybeShowIntro(state);
        _speakCurrent(state);
      }
    });
  }

  /// Shows the flamingo intro (once) for the first question when visible.
  /// Unlike the other games the intro speaks this game's instruction itself —
  /// there is no separate per-question audio — so the question it plays over
  /// counts as already read.
  void _maybeShowIntro(SayThisOrThatLoaded state) {
    if (!isVisible) return;
    final shouldShow = isMixMode
        ? !hasShownFlamingo
        : (!hasShownFlamingo &&
              state.currentItemIndex == 0 &&
              state.answerStatus == STTAnswerStatus.none);
    if (shouldShow) {
      _lastSpokenIndex = state.currentItemIndex;
    }
    checkAndShowFlamingoOnLoad(shouldShow: shouldShow);
  }

  /// Read the instruction once per fresh, visible question. Standalone mode
  /// walks through several questions and only the first is covered by the
  /// intro, so every question after it has to be read here.
  void _speakCurrent(SayThisOrThatLoaded state) {
    if (!isVisible) return;
    if (showFlamingo) return; // let the intro finish first
    if (state.answerStatus != STTAnswerStatus.none) return;
    if (_lastSpokenIndex == state.currentItemIndex) return;
    _lastSpokenIndex = state.currentItemIndex;
    _speakInstruction();
  }

  Future<void> _speakInstruction() async {
    // Let the score screen finish popping before speaking.
    await Future.delayed(const Duration(milliseconds: 400));
    if (!mounted || !isVisible || showFlamingo) return;
    // Rewind first so the celebration audio still running from the previous
    // question doesn't play over the instruction.
    await SoundService.stop();
    await SoundService.playAndWait(
      _introSoundPath,
      timeout: const Duration(seconds: 10),
    );
  }

  Future<void> _handleCorrectAnswer(
    BuildContext context,
    SayThisOrThatLoaded state,
    SayThisOrThatBloc bloc,
    NavigatorState nav,
    ModalRoute? hostRoute,
  ) async {
    if (_isHandlingCorrect) return;
    _isHandlingCorrect = true;

    await SoundService.stop();
    await SoundService.stopPrompt();

    if (!mounted || hostRoute == null || !hostRoute.isActive) return;

    await SoundService.playAndWait('assets/sounds/winner-game-sound.mp3');

    if (!mounted || !hostRoute.isActive) return;

    await Future.delayed(const Duration(seconds: 1));

    if (!mounted || !hostRoute.isActive) return;

    final compliments = GameSoundConstants.speechCompliments;
    final randomIndex = Random().nextInt(compliments.length);
    await SoundService.playAndWait(compliments[randomIndex]);

    if (!mounted || !hostRoute.isActive) return;

    final sentence = state.currentItem.refText;
    nav.push(
      MaterialPageRoute(
        builder: (_) => SpeechScoreScreen.fromState(
          sentence: sentence,
          state: state,
          isLastItem: state.currentItemIndex == state.items.length - 1,
          congratsSoundAssetPath: 'assets/sounds/yahoo_flamingo_sound.mp3',
          onContinue: () {
            widget.onScoreResult?.call(
              MixModeScoreResult.fromState(target: sentence, state: state),
            );
            if (widget.onComplete != null) {
              widget.onComplete!();
            } else {
              bloc.add(NextQuestionSTT());
            }
          },
        ),
      ),
    );
  }

  @override
  void didUpdateWidget(_SayThisOrThatView oldWidget) {
    super.didUpdateWidget(oldWidget);
    handleVisibilityChange(oldWidget.isVisible, widget.isVisible);
  }

  @override
  void dispose() {
    if (!isMixMode) {
      SoundService.stop();
    }
    super.dispose();
  }

  Widget _buildLoadingState() {
    return Container(
      color: const Color(0xFFE6F5FF),
      child: Center(
        child: CircularProgressIndicator(
          valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF2EABFB)),
        ),
      ),
    );
  }

  Widget _buildErrorState(String message) {
    return Container(
      color: const Color(0xFFE6F5FF),
      child: Center(
        child: Padding(
          padding: scaler.pa(20),
          child: Text(
            message,
            style: TextStyle(
              color: Colors.black87,
              fontSize: scaler.f(18),
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }

  /// The prompt card: pointing hand on the left, object image (in a dashed
  /// circle) on the right. White rounded card with the dashed border inset ~5px
  /// (white padding around it, dash drawn inside).
  Widget _buildTopCard(SayThisOrThatLoaded state) {
    final item = state.currentItem;
    final outerRadius = BorderRadius.only(
      topLeft: Radius.circular(scaler.r(40)),
      topRight: Radius.circular(scaler.r(40)),
      bottomLeft: Radius.circular(scaler.r(20)),
      bottomRight: Radius.circular(scaler.r(20)),
    );
    final innerRadius = BorderRadius.only(
      topLeft: Radius.circular(scaler.r(35)),
      topRight: Radius.circular(scaler.r(35)),
      bottomLeft: Radius.circular(scaler.r(15)),
      bottomRight: Radius.circular(scaler.r(15)),
    );

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: outerRadius,
      ),
      padding: EdgeInsets.all(scaler.w(5)),
      child: CustomPaint(
        foregroundPainter: _DashedBorderPainter(
          color: const Color(0xFF2EABFB),
          strokeWidth: 1.0,
          borderRadius: innerRadius,
        ),
        child: Padding(
          padding: EdgeInsets.all(scaler.w(14)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: scaler.w(96), child: _buildHand(item)),
              SizedBox(width: scaler.w(8)),
              Expanded(child: _buildImageCircle(item)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHand(SayThisOrThatItem item) {
    final hand = Transform.rotate(
      angle: -25,
      child: SvgPicture.asset(
        'assets/images/say-this-or-that-hand.svg',
        width: scaler.w(62),
      ),
    );

    return Align(
      alignment: Alignment.bottomLeft,
      child: hand,
    );
  }

  Widget _buildImageCircle(SayThisOrThatItem item) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final base = constraints.biggest.shortestSide;
        // "that" → the object is far: pinned to the top-right corner.
        // "this" → the object is near: pinned bottom-left, then nudged further
        // left still so it sits right by the pointing hand.
        final diameter = base * 0.75;

        final circle = SizedBox(
          width: diameter,
          height: diameter,
          child: CustomPaint(
            foregroundPainter: _DashedCirclePainter(
              color: const Color(0xFF2EABFB),
              strokeWidth: 1.5,
            ),
            child: Container(
              decoration: const BoxDecoration(
                color: Color(0xFFFFFFFF),
                shape: BoxShape.circle,
              ),
              padding: EdgeInsets.all(diameter * 0.2),
              child: _buildObjectImage(item.image),
            ),
          ),
        );

        return Transform.translate(
          offset: Offset(item.isThis ? -scaler.w(80) : 0, 0),
          child: Align(
            alignment: item.isThis ? Alignment.center : Alignment.topRight,
            child: circle,
          ),
        );
      },
    );
  }

  /// Renders the object from an svg/png asset or a network URL.
  Widget _buildObjectImage(String url) {
    final isNetwork = url.startsWith('http');
    Widget broken() => Center(
      child: Icon(Icons.broken_image, size: scaler.s(40), color: Colors.black26),
    );

    if (url.toLowerCase().endsWith('.svg')) {
      return isNetwork
          ? SvgPicture.network(url, fit: BoxFit.contain)
          : SvgPicture.asset(url, fit: BoxFit.contain);
    }
    if (isNetwork) {
      return Image.network(
        url,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => broken(),
      );
    }
    return Image.asset(
      url,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) => broken(),
    );
  }

  Widget _buildAnswerContainer(SayThisOrThatLoaded state) {
    final hasAnswer =
        state.answerStatus != STTAnswerStatus.none &&
        state.userAnswer.isNotEmpty;

    Widget content;

    if (hasAnswer) {
      const idleColor = Color(0xFF0098FA);
      const incorrectColor = Color(0xFFE05348);

      List<TextSpan> spans;
      final answerWords = state.currentItem.refText.split(RegExp(r'\s+'));

      if (state.answerStatus == STTAnswerStatus.correct &&
          state.evaluationResult != null &&
          state.evaluationResult!.isNotEmpty) {
        spans = SpeechFeedbackHelper.buildSpeechFeedbackSpans(
          sentence: state.currentItem.refText,
          userAnswer: state.currentItem.refText,
          status: SpeechFeedbackStatus.correct,
          evaluationResult: state.evaluationResult,
        );
      } else if (state.answerStatus == STTAnswerStatus.incorrect) {
        spans = [
          for (int i = 0; i < answerWords.length; i++) ...[
            if (i > 0) const TextSpan(text: ' '),
            TextSpan(
              text: answerWords[i],
              style: const TextStyle(color: incorrectColor),
            ),
          ],
        ];
      } else {
        spans = [
          for (int i = 0; i < answerWords.length; i++) ...[
            if (i > 0) const TextSpan(text: ' '),
            TextSpan(
              text: answerWords[i],
              style: const TextStyle(color: idleColor),
            ),
          ],
        ];
      }

      content = RichText(
        textAlign: TextAlign.center,
        text: TextSpan(
          style: TextStyle(
            fontSize: scaler.f(spans.length >= 4 ? 35 : 40),
            fontWeight: FontWeight.w800,
            fontFamily: 'Outfit',
          ),
          children: spans,
        ),
      );
    } else {
      final bool flamingoFinished = hasShownFlamingo && !showFlamingo;
      if (flamingoFinished) {
        final isListening =
            state.microphoneState == STTMicrophoneState.listening;
        final isProcessing =
            state.microphoneState == STTMicrophoneState.processing;

        content = Center(
          child: AnimatedOpacity(
            opacity: isProcessing ? 0.0 : 1.0,
            duration: const Duration(milliseconds: 250),
            child: VoiceVisualizer(
              scaler: scaler,
              dbStream: context.read<SayThisOrThatBloc>().dbLevelStream,
              isListening: isListening,
            ),
          ),
        );
      } else {
        content = SizedBox(height: scaler.h(28));
      }
    }

    final flamingoHeight = scaler.h(130);
    final flamingoOverhang = scaler.h(20);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Padding(
          padding: EdgeInsets.only(top: flamingoOverhang),
          child: Stack(
            children: [
              Positioned.fill(
                child: SvgPicture.asset(
                  'assets/images/answer-bubble.svg',
                  fit: BoxFit.fill,
                ),
              ),
              SizedBox(
                width: double.infinity,
                height: scaler.h(200),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    scaler.w(20),
                    scaler.h(20),
                    scaler.w(20),
                    scaler.h(20),
                  ),
                  child: Center(child: content),
                ),
              ),
            ],
          ),
        ),
        Positioned(
          top: -flamingoOverhang,
          left: scaler.w(-10),
          child: Image.asset(
            'assets/images/new-flamingo.png',
            height: flamingoHeight,
          ),
        ),
      ],
    );
  }

  Widget _buildMicrophoneButton(
    SayThisOrThatLoaded state,
    SayThisOrThatBloc bloc,
  ) {
    Color backgroundColor;
    Widget iconChild;

    if (state.microphoneState == STTMicrophoneState.processing) {
      backgroundColor = const Color(0xFFFFFFFF);
      iconChild = Center(
        child: CustomLoadingIndicator(width: scaler.w(80), height: scaler.h(80)),
      );
    } else if (state.microphoneState == STTMicrophoneState.listening) {
      backgroundColor = const Color(0xFF0098FA);
      iconChild = Center(
        child: SvgPicture.asset(
          'assets/images/speech_icon.svg',
          width: scaler.w(34),
          height: scaler.h(34),
          colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
        ),
      );
    } else {
      backgroundColor = const Color(0xFFFFFFFF);
      iconChild = Center(
        child: SvgPicture.asset(
          'assets/images/mic_icon.svg',
          width: scaler.w(30),
          height: scaler.h(35),
          colorFilter: const ColorFilter.mode(
            Color(0xFF1C274C),
            BlendMode.srcIn,
          ),
        ),
      );
    }

    String labelText;
    if (state.microphoneState == STTMicrophoneState.processing) {
      labelText = 'Processing...';
    } else if (state.microphoneState == STTMicrophoneState.listening) {
      labelText = 'Listening...';
    } else if (state.answerStatus == STTAnswerStatus.incorrect) {
      labelText = 'Tap to retry';
    } else {
      labelText = 'Tap to speak';
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTapDown: (_) => setState(() => _isMicPressed = true),
          onTapUp: (_) => setState(() => _isMicPressed = false),
          onTapCancel: () => setState(() => _isMicPressed = false),
          onTap: () {
            if (state.answerStatus == STTAnswerStatus.incorrect) {
              bloc.add(RetryQuestionSTT());
            } else if (state.microphoneState == STTMicrophoneState.idle &&
                state.answerStatus == STTAnswerStatus.none) {
              // Silence the instruction so the mic doesn't record it.
              SoundService.stop();
              bloc.add(StartListeningSTT());
            } else if (state.microphoneState == STTMicrophoneState.listening) {
              bloc.add(StopListeningSTT());
            }
          },
          child: AnimatedScale(
            scale: _isMicPressed ? 1.12 : 1.0,
            duration: const Duration(milliseconds: 150),
            child: Container(
              width: scaler.w(70),
              height: scaler.h(70),
              decoration: BoxDecoration(
                color: backgroundColor,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: iconChild,
            ),
          ),
        ),
        SizedBox(height: scaler.h(8)),
        Text(
          labelText,
          style: TextStyle(
            fontSize: scaler.f(12),
            color: const Color(0xFF2E2E2E),
          ),
        ),
      ],
    );
  }

  void _onFlamingoComplete() {
    handleFlamingoAnimationComplete();
  }

  @override
  Widget build(BuildContext context) {
    scaler = ScreenScaler(context);

    return FlamingoOverlay(
      soundAssetPath: _introSoundPath,
      show: showFlamingo,
      onAnimationComplete: _onFlamingoComplete,
      child: Scaffold(
        backgroundColor: const Color(0xFFE6F5FF),
        appBar: widget.hideAppBar
            ? null
            : AppBar(
                centerTitle: true,
                title: Text(
                  widget.title ?? 'Say This or That',
                  style: TextStyle(
                    color: const Color(0xFF2EABFB),
                    fontWeight: FontWeight.w600,
                    fontSize: scaler.f(20),
                  ),
                ),
                backgroundColor: const Color(0xFFE6F5FF),
                elevation: 0,
                leading: Padding(
                  padding: EdgeInsets.only(left: scaler.w(16)),
                  child: CustomCloseButton(
                    onPressed: () {
                      SoundService.stop();
                      Navigator.of(
                        context,
                        rootNavigator: true,
                      ).pushNamedAndRemoveUntil('/home', (route) => false);
                    },
                  ),
                ),
              ),
        body: Stack(
          children: [
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: SvgPicture.asset(
                'assets/images/speak-game-bg.svg',
                fit: BoxFit.fitWidth,
              ),
            ),
            Positioned.fill(
              child: SafeArea(
                child: BlocConsumer<SayThisOrThatBloc, SayThisOrThatState>(
                  listener: (context, state) {
                    if (state is SayThisOrThatCompleted) {
                      SoundService.stop();
                      Navigator.of(
                        context,
                        rootNavigator: true,
                      ).pushNamedAndRemoveUntil('/home', (route) => false);
                      return;
                    }
                    if (state is SayThisOrThatLoaded) {
                      // Mark data loaded on every Loaded emission (not only when
                      // the flamingo is about to show) so a 2nd consecutive
                      // segment of this game in mix mode still resolves its
                      // visibility/flamingo state correctly.
                      markDataLoaded();
                      if (state.answerStatus == STTAnswerStatus.none) {
                        _isHandlingCorrect = false;
                        _maybeShowIntro(state);
                        _speakCurrent(state);
                      }
                      if (state.answerStatus == STTAnswerStatus.correct) {
                        final bloc = context.read<SayThisOrThatBloc>();
                        final nav = Navigator.of(context, rootNavigator: true);
                        final hostRoute = ModalRoute.of(context);
                        _handleCorrectAnswer(
                          context,
                          state,
                          bloc,
                          nav,
                          hostRoute,
                        );
                      }
                    }
                  },
                  builder: (context, state) {
                    if (state is SayThisOrThatLoading) {
                      return _buildLoadingState();
                    }
                    if (state is SayThisOrThatError) {
                      return _buildErrorState(state.message);
                    }
                    if (state is SayThisOrThatLoaded) {
                      final bloc = context.read<SayThisOrThatBloc>();
                      final isCorrect =
                          state.answerStatus == STTAnswerStatus.correct;

                      return Padding(
                        padding: EdgeInsets.fromLTRB(
                          scaler.w(16),
                          scaler.h(12),
                          scaler.w(16),
                          scaler.h(16),
                        ),
                        child: Column(
                          children: [
                            SizedBox(
                              height: scaler.h(240),
                              child: _buildTopCard(state),
                            ),
                            SizedBox(height: scaler.h(40)),
                            _buildAnswerContainer(state),
                            const Spacer(),
                            SizedBox(
                              height: scaler.h(100),
                              child: Center(
                                child: (showFlamingo || isCorrect)
                                    ? const SizedBox.shrink()
                                    : _buildMicrophoneButton(state, bloc),
                              ),
                            ),
                            SizedBox(height: scaler.h(16)),
                          ],
                        ),
                      );
                    }
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
