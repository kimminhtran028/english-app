import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mingo_games/web/net_image.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/features/complete_the_sentence/bloc/complete_the_sentence_bloc.dart';
import 'package:mingo_games/features/complete_the_sentence/bloc/complete_the_sentence_event.dart';
import 'package:mingo_games/features/complete_the_sentence/bloc/complete_the_sentence_state.dart';
import 'package:mingo_games/core/constants/game_sound_constants.dart';
import 'package:mingo_games/utils/sound_service.dart';
import 'package:mingo_games/utils/speech_feedback_helper.dart';
import 'package:mingo_games/features/mix_mode/models/mix_mode_score_result.dart';
import 'package:mingo_games/widgets/flamingo_overlay.dart';
import 'package:mingo_games/widgets/mixins/flamingo_mix_mode_mixin.dart';
import 'package:mingo_games/widgets/custom_close_button.dart';
import 'package:mingo_games/features/complete_the_sentence/model/complete_the_sentence_model.dart';
import 'package:mingo_games/widgets/speech_score_screen.dart';
import 'package:mingo_games/widgets/custom_loading_indicator.dart';
import 'package:mingo_games/core/constants/app_icons.dart';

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

class _BubbleTailPainter extends CustomPainter {
  final Color color;
  const _BubbleTailPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_BubbleTailPainter old) => old.color != color;
}

class CompleteTheSentenceScreen extends StatelessWidget {
  const CompleteTheSentenceScreen({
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
      create:
          (context) =>
              CompleteTheSentenceBloc(gameData: gameData)
                ..add(LoadCompleteTheSentence(gameData: gameData)),
      child: _CompleteTheSentenceView(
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

class _CompleteTheSentenceView extends StatefulWidget {
  const _CompleteTheSentenceView({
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
  State<_CompleteTheSentenceView> createState() =>
      _CompleteTheSentenceViewState();
}

class _CompleteTheSentenceViewState extends State<_CompleteTheSentenceView>
    with FlamingoMixModeMixin<_CompleteTheSentenceView> {
  late ScreenScaler scaler;
  bool _isMicPressed = false;
  String? _currentAudioUrl;
  String? _lastPlayedAudioUrl;
  bool _isHandlingCorrect = false;

  Future<void> _handleCorrectAnswer(
    BuildContext context,
    CompleteTheSentenceLoaded state,
    CompleteTheSentenceBloc bloc,
    NavigatorState nav,
    ModalRoute? hostRoute,
  ) async {
    if (_isHandlingCorrect) return;
    _isHandlingCorrect = true;

    // 1. Stop any running audio (Do not read the correct answer again for Game ID 9)
    await SoundService.stop();
    await SoundService.stopPrompt();

    if (!mounted || hostRoute == null || !hostRoute.isActive) return;

    // 2. Play standard correct game sound: winner-game-sound.mp3
    await SoundService.playAndWait('assets/sounds/winner-game-sound.mp3');

    if (!mounted || !hostRoute.isActive) return;

    // 3. Wait 1s
    await Future.delayed(const Duration(seconds: 1));

    if (!mounted || !hostRoute.isActive) return;

    // 4. Play random compliment sound
    final compliments = GameSoundConstants.speechCompliments;
    final randomIndex = Random().nextInt(compliments.length);
    await SoundService.playAndWait(compliments[randomIndex]);

    if (!mounted || !hostRoute.isActive) return;

    // 5. Open SpeechScoreScreen with yahoo_flamingo_sound.mp3
    final sentence = state.userAnswer.isNotEmpty
        ? state.userAnswer
        : (state.currentItem.answers.isNotEmpty
            ? state.currentItem.answers.first
            : '');
    nav.push(
      MaterialPageRoute(
        builder:
            (_) => SpeechScoreScreen.fromState(
              sentence: sentence,
              state: state,
              isLastItem: state.currentItemIndex == state.items.length - 1,
              congratsSoundAssetPath: 'assets/sounds/yahoo_flamingo_sound.mp3',
              onContinue: () {
                widget.onScoreResult?.call(
                  MixModeScoreResult.fromState(
                    target: sentence,
                    state: state,
                  ),
                );
                if (widget.onComplete != null) {
                  widget.onComplete!();
                } else {
                  bloc.add(NextQuestion());
                }
              },
            ),
      ),
    );
  }

  @override
  bool get isVisible => widget.isVisible;

  @override
  bool get isMixMode => widget.gameData != null;

  @override
  void didUpdateWidget(_CompleteTheSentenceView oldWidget) {
    super.didUpdateWidget(oldWidget);
    handleVisibilityChange(oldWidget.isVisible, widget.isVisible);

    if (!oldWidget.isVisible && widget.isVisible && isMixMode) {
      final state = context.read<CompleteTheSentenceBloc>().state;
      if (state is CompleteTheSentenceLoaded) {
        _currentAudioUrl = state.currentItem.audio;
        final shouldShow = !hasShownFlamingo;
        checkAndShowFlamingoOnLoad(shouldShow: shouldShow);

        if (!shouldShow) {
          _playCurrentAudio(_currentAudioUrl);
        }
      }
    }
  }

  void _playCurrentAudio(String? audioUrl) {
    if (audioUrl == null || audioUrl.isEmpty) return;
    _lastPlayedAudioUrl = audioUrl;
    SoundService.playUrl(audioUrl);
  }

  void _onFlamingoComplete(String? audioUrl) {
    handleFlamingoAnimationComplete();
    if (mounted && isVisible) {
      _playCurrentAudio(audioUrl);
    }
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
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF2EABFB)),
            ),
            SizedBox(height: scaler.h(20)),
            Text(
              'Loading games...',
              style: TextStyle(
                color: Colors.black87,
                fontSize: scaler.f(16),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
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
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.error_outline,
                size: scaler.s(64),
                color: Colors.black87,
              ),
              SizedBox(height: scaler.h(20)),
              Text(
                message,
                style: TextStyle(
                  color: Colors.black87,
                  fontSize: scaler.f(18),
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGameImage(String? imagePath) {
    if (imagePath == null || imagePath.isEmpty) {
      return Image.asset(
        'assets/images/word-scramble/rabit.png',
        fit: BoxFit.contain,
      );
    }

    if (imagePath.startsWith('http://') || imagePath.startsWith('https://')) {
      return CachedNetworkImage(
        imageUrl: imagePath,
        fit: BoxFit.contain,
        placeholder:
            (context, url) => const Center(child: CircularProgressIndicator()),
        errorWidget:
            (context, url, error) => Image.asset(
              'assets/images/word-scramble/rabit.png',
              fit: BoxFit.contain,
            ),
      );
    } else {
      return Image.asset(imagePath, fit: BoxFit.contain);
    }
  }

  Widget _buildImageContainer(CompleteTheSentenceLoaded state) {
    final borderRadius = BorderRadius.only(
      topLeft: Radius.circular(scaler.r(40)),
      topRight: Radius.circular(scaler.r(40)),
      bottomLeft: Radius.circular(scaler.r(20)),
      bottomRight: Radius.circular(scaler.r(20)),
    );
    final innerRadius = BorderRadius.only(
      topLeft: Radius.circular(scaler.r(28)),
      topRight: Radius.circular(scaler.r(28)),
      bottomLeft: Radius.circular(scaler.r(12)),
      bottomRight: Radius.circular(scaler.r(12)),
    );
    return CustomPaint(
      foregroundPainter: _DashedBorderPainter(
        color: const Color(0xFF2EABFB),
        strokeWidth: 1.0,
        borderRadius: borderRadius,
      ),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: borderRadius,
        ),
        child: Container(
          margin: EdgeInsets.fromLTRB(
            scaler.w(12),
            scaler.w(12),
            scaler.w(12),
            scaler.h(20),
          ),
          decoration: BoxDecoration(
            color: const Color(0xFFE6F5FF),
            borderRadius: innerRadius,
          ),
          child: ClipRRect(
            borderRadius: innerRadius,
            child: _buildGameImage(state.currentItem.sample),
          ),
        ),
      ),
    );
  }

  List<TextSpan> _buildSegmentSpans(List<ContentSegment> segments) {
    final spans = <TextSpan>[];
    for (int i = 0; i < segments.length; i++) {
      if (i > 0) spans.add(const TextSpan(text: ' '));
      final seg = segments[i];
      if (seg.type == 'input') {
        spans.add(const TextSpan(
          text: '_____',
          style: TextStyle(
            decorationColor: Colors.white,
            color: Colors.white70,
          ),
        ));
      } else {
        spans.add(TextSpan(text: seg.value));
      }
    }
    return spans;
  }

  Widget _buildSentenceCard(CompleteTheSentenceLoaded state) {
    final audioUrl = state.currentItem.audio;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFF0098FA),
            borderRadius: BorderRadius.circular(scaler.r(20)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0098FA).withValues(alpha: 0.2),
                blurRadius: 0,
                offset: const Offset(6, 6),
              ),
            ],
          ),
          padding: EdgeInsets.symmetric(
            horizontal: scaler.w(16),
            vertical: scaler.h(14),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              GestureDetector(
                onTap: () {
                  if (audioUrl != null && audioUrl.isNotEmpty) {
                    _playCurrentAudio(audioUrl);
                  }
                },
                child: Icon(
                  MingCute.volume_line,
                  size: scaler.s(28),
                  color: Colors.white,
                ),
              ),
              SizedBox(width: scaler.w(10)),
              Expanded(
                child: RichText(
                  text: TextSpan(
                    style: TextStyle(
                      fontSize: scaler.f(24),
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                    children: _buildSegmentSpans(state.currentItem.segments),
                  ),
                ),
              ),
            ],
          ),
        ),
        Positioned(
          bottom: -scaler.h(19),
          left: scaler.w(60),
          child: CustomPaint(
            painter: _BubbleTailPainter(
              color: const Color(0xFF0098FA).withValues(alpha: 0.2),
            ),
            size: Size(scaler.w(22), scaler.h(14)),
          ),
        ),
      ],
    );
  }

  List<InlineSpan> _buildAnswerSpans(
    CompleteTheSentenceLoaded state, {
    required bool hasAnswer,
    required double answerFontSize,
    required String animationKey,
  }) {
    const grayColor = Color(0xFF9AA5B1);
    const inputPlaceholderColor = Color(0xFF0098FA);
    const incorrectColor = Color(0xFFE05348);
    const grayStyle = TextStyle(color: grayColor);

    final preWords = <String>[];
    final postWords = <String>[];
    bool seenInput = false;
    for (final seg in state.currentItem.segments) {
      if (seg.type == 'input') {
        seenInput = true;
        continue;
      }
      final trimmed = seg.value.trim();
      final words =
          trimmed.isEmpty ? const <String>[] : trimmed.split(RegExp(r'\s+'));
      (seenInput ? postWords : preWords).addAll(words);
    }

    final spans = <InlineSpan>[];
    bool first = true;
    void addGap() {
      if (!first) spans.add(const TextSpan(text: ' '));
      first = false;
    }

    void addWord(String text, TextStyle style) {
      addGap();
      spans.add(TextSpan(text: text, style: style));
    }

    void addInputSlot({
      List<TextSpan>? wordSpans,
      required String slotText,
      required Color lineColor,
      required int dashCount,
    }) {
      addGap();
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.bottom,
          child: _buildInputSlot(
            wordSpans: wordSpans,
            slotText: slotText,
            fontSize: answerFontSize,
            animationKey: animationKey,
            lineColor: lineColor,
            dashCount: dashCount,
          ),
        ),
      );
    }

    final answerRef =
        state.currentItem.answers.isNotEmpty
            ? state.currentItem.answers.first
            : '';
    final refTokens =
        answerRef.trim().isEmpty
            ? const <String>[]
            : answerRef.trim().split(RegExp(r'\s+'));
    final knownCount = preWords.length + postWords.length;
    final bool fullSentence = refTokens.length > knownCount;
    final int inputStart = fullSentence ? preWords.length : 0;
    final int inputEnd =
        fullSentence ? refTokens.length - postWords.length : refTokens.length;
    final expectedInputText = refTokens
        .sublist(
          inputStart.clamp(0, refTokens.length),
          inputEnd.clamp(inputStart, refTokens.length),
        )
        .join(' ');
    final String slotText = expectedInputText.isEmpty ? '___' : expectedInputText;
    final int dashCount = expectedInputText
        .replaceAll(' ', '')
        .length
        .clamp(3, 14);

    for (final w in preWords) {
      addWord(w, grayStyle);
    }

    if (!hasAnswer) {
      addInputSlot(
        wordSpans: null,
        slotText: slotText,
        lineColor: inputPlaceholderColor,
        dashCount: dashCount,
      );
    } else {
      final answerWords =
          state.userAnswer.trim().isEmpty
              ? const <String>[]
              : state.userAnswer.trim().split(RegExp(r'\s+'));

      final inputWords = answerWords.sublist(
        inputStart.clamp(0, answerWords.length),
        inputEnd.clamp(inputStart, answerWords.length),
      );
      final inputText = inputWords.join(' ');

      if (inputText.isEmpty) {
        addInputSlot(
          wordSpans: null,
          slotText: slotText,
          lineColor: inputPlaceholderColor,
          dashCount: dashCount,
        );
      } else {
        final bool isIncorrect = state.answerStatus == AnswerStatus.incorrect;

        List<TextSpan> wordSpans;
        if (isIncorrect) {
          wordSpans = [
            for (int i = 0; i < inputWords.length; i++) ...[
              if (i > 0) const TextSpan(text: ' '),
              TextSpan(
                text: inputWords[i],
                style: const TextStyle(color: incorrectColor),
              ),
            ],
          ];
        } else {
          final eval = state.evaluationResult;
          final slicedEval =
              (eval != null && eval.length >= inputEnd)
                  ? eval.sublist(inputStart, inputEnd)
                  : null;
          wordSpans = SpeechFeedbackHelper.buildSpeechFeedbackSpans(
            sentence: inputText,
            userAnswer: inputText,
            status: SpeechFeedbackStatus.correct,
            evaluationResult: slicedEval,
          );
        }

        addInputSlot(
          wordSpans: wordSpans,
          slotText: inputText,
          lineColor: isIncorrect ? incorrectColor : inputPlaceholderColor,
          dashCount: dashCount,
        );
      }
    }

    for (final w in postWords) {
      addWord(w, grayStyle);
    }

    return spans;
  }

  Widget _buildInputSlot({
    required List<TextSpan>? wordSpans,
    required String slotText,
    required double fontSize,
    required String animationKey,
    required Color lineColor,
    required int dashCount,
  }) {
    final baseStyle = TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w800,
      fontFamily: 'Outfit',
    );

    final Widget content =
        wordSpans == null
            ? Text(
              slotText,
              style: baseStyle.copyWith(color: Colors.transparent),
            )
            : TweenAnimationBuilder<double>(
              key: ValueKey('input-slot-$animationKey'),
              tween: Tween(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutCubic,
              builder: (context, t, child) {
                return Opacity(
                  opacity: t.clamp(0.0, 1.0),
                  child: Transform.translate(
                    offset: Offset(0, (1 - t) * scaler.h(90)),
                    child: child,
                  ),
                );
              },
              child: RichText(
                text: TextSpan(style: baseStyle, children: wordSpans),
              ),
            );

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        Transform.translate(offset: Offset(0, scaler.h(2)), child: content),
        Transform.translate(
          offset: Offset(0, scaler.h(5)),
          child: Text('_' * dashCount, style: baseStyle.copyWith(color: lineColor)),
        ),
      ],
    );
  }

  Widget _buildAnswerContainer(BuildContext context, CompleteTheSentenceLoaded state) {
    final hasAnswer =
        state.answerStatus != AnswerStatus.none && state.userAnswer.isNotEmpty;

    final answerFontSize = scaler.f(state.userAnswer.length > 4 ? 28 : 34);

    final Widget content = RichText(
      textAlign: TextAlign.center,
      text: TextSpan(
        style: TextStyle(
          fontSize: answerFontSize,
          fontWeight: FontWeight.w800,
          fontFamily: 'Outfit',
        ),
        children: _buildAnswerSpans(
          state,
          hasAnswer: hasAnswer,
          answerFontSize: answerFontSize,
          animationKey: state.animationKey,
        ),
      ),
    );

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
    CompleteTheSentenceLoaded state,
    CompleteTheSentenceBloc bloc,
  ) {
    Color backgroundColor;
    Widget iconChild;

    if (state.microphoneState == MicrophoneState.processing) {
      backgroundColor = const Color(0xFFFFFFFF);
      iconChild = Center(
        child: CustomLoadingIndicator(
          width: scaler.w(80),
          height: scaler.h(80),
        ),
      );
    } else if (state.microphoneState == MicrophoneState.listening) {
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
    if (state.microphoneState == MicrophoneState.processing) {
      labelText = 'Processing...';
    } else if (state.microphoneState == MicrophoneState.listening) {
      labelText = 'Listening...';
    } else if (state.answerStatus == AnswerStatus.incorrect) {
      labelText = 'Tap to retry';
    } else {
      labelText = 'Tap to say';
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTapDown: (_) {
            setState(() => _isMicPressed = true);
          },
          onTapUp: (_) {
            setState(() => _isMicPressed = false);
          },
          onTapCancel: () {
            setState(() => _isMicPressed = false);
          },
          onTap: () {
            if (state.answerStatus == AnswerStatus.incorrect) {
              bloc.add(RetryQuestion());
            } else if (state.microphoneState == MicrophoneState.idle &&
                state.answerStatus == AnswerStatus.none) {
              bloc.add(StartListening());
            } else if (state.microphoneState == MicrophoneState.listening) {
              bloc.add(StopListening());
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

  @override
  Widget build(BuildContext context) {
    scaler = ScreenScaler(context);

    return FlamingoOverlay(
      soundAssetPath: 'assets/sounds/say-to-build-a-sentence.mp3',
      show: showFlamingo,
      onAnimationComplete: () => _onFlamingoComplete(_currentAudioUrl),
      child: Scaffold(
        backgroundColor: const Color(0xFFE6F5FF),
        appBar:
            widget.hideAppBar
                ? null
                : AppBar(
                  centerTitle: true,
                  title: Text(
                    widget.title ?? 'Complete the Sentence',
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
                child: BlocConsumer<
                  CompleteTheSentenceBloc,
                  CompleteTheSentenceState
                >(
                  listener: (context, state) {
                    if (state is CompleteTheSentenceCompleted) {
                      SoundService.stop();
                      Navigator.of(
                        context,
                        rootNavigator: true,
                      ).pushNamedAndRemoveUntil('/home', (route) => false);
                      return;
                    }
                    if (state is CompleteTheSentenceLoaded) {
                      _currentAudioUrl = state.currentItem.audio;
                      if (state.answerStatus == AnswerStatus.none) {
                        _isHandlingCorrect = false;
                      }

                      final shouldShowFlamingo =
                          isMixMode
                              ? (!hasShownFlamingo && isVisible)
                              : (!hasShownFlamingo &&
                                  state.currentItemIndex == 0 &&
                                  state.answerStatus == AnswerStatus.none);
                      checkAndShowFlamingoOnLoad(
                        shouldShow: shouldShowFlamingo,
                      );

                      if (!shouldShowFlamingo &&
                          state.answerStatus == AnswerStatus.none &&
                          state.microphoneState == MicrophoneState.idle &&
                          isVisible &&
                          _lastPlayedAudioUrl != state.currentItem.audio) {
                        _playCurrentAudio(state.currentItem.audio);
                      }

                      if (state.answerStatus == AnswerStatus.correct) {
                        final bloc =
                            context.read<CompleteTheSentenceBloc>();
                        final nav = Navigator.of(
                          context,
                          rootNavigator: true,
                        );
                        final hostRoute = ModalRoute.of(context);
                        _handleCorrectAnswer(context, state, bloc, nav, hostRoute);
                      }
                    }
                  },
                  builder: (context, state) {
                    if (state is CompleteTheSentenceLoading) {
                      return _buildLoadingState();
                    }

                    if (state is CompleteTheSentenceError) {
                      return _buildErrorState(state.message);
                    }

                    if (state is CompleteTheSentenceLoaded) {
                      final bloc =
                          context.read<CompleteTheSentenceBloc>();
                      final isCorrect =
                          state.answerStatus == AnswerStatus.correct;

                      return Padding(
                        padding: EdgeInsets.fromLTRB(
                          scaler.w(16),
                          scaler.h(12),
                          scaler.w(16),
                          scaler.h(16),
                        ),
                        child: Column(
                          children: [
                            Expanded(
                              child: _buildImageContainer(state),
                            ),
                            Transform.translate(
                              offset: Offset(0, -scaler.h(20)),
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: scaler.w(12),
                                ),
                                child: _buildSentenceCard(state),
                              ),
                            ),
                            SizedBox(height: scaler.h(20)),
                            _buildAnswerContainer(context, state),
                            SizedBox(
                              height: scaler.h(100),
                              child: Center(
                                child:
                                    (showFlamingo || isCorrect)
                                        ? const SizedBox.shrink()
                                        : _buildMicrophoneButton(
                                          state,
                                          bloc,
                                        ),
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
