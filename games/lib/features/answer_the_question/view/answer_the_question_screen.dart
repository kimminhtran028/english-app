import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/features/answer_the_question/bloc/answer_the_question_bloc.dart';
import 'package:mingo_games/features/answer_the_question/bloc/answer_the_question_event.dart';
import 'package:mingo_games/features/answer_the_question/bloc/answer_the_question_state.dart';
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
import 'package:mingo_games/core/constants/app_icons.dart';
import 'dart:async';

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

class AnswerTheQuestionScreen extends StatelessWidget {
  const AnswerTheQuestionScreen({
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
              AnswerTheQuestionBloc(gameData: gameData)
                ..add(LoadAnswerTheQuestion(gameData: gameData)),
      child: _AnswerTheQuestionView(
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

class _AnswerTheQuestionView extends StatefulWidget {
  const _AnswerTheQuestionView({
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
  State<_AnswerTheQuestionView> createState() => _AnswerTheQuestionViewState();
}

class _AnswerTheQuestionViewState extends State<_AnswerTheQuestionView>
    with FlamingoMixModeMixin<_AnswerTheQuestionView> {
  late ScreenScaler scaler;
  bool _isMicPressed = false;
  int _lastPlayedIndex = -1;
  bool _isHandlingCorrect = false;

  Future<void> _handleCorrectAnswer(
    BuildContext context,
    AnswerTheQuestionLoaded state,
    AnswerTheQuestionBloc bloc,
    NavigatorState nav,
    ModalRoute? hostRoute,
  ) async {
    if (_isHandlingCorrect) return;
    _isHandlingCorrect = true;

    // 1. Stop any running audio (Do not read the correct answer again for Game ID 24)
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
    final sentence = state.currentItem.answer;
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
                  bloc.add(NextQuestionATQ());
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
  void didUpdateWidget(_AnswerTheQuestionView oldWidget) {
    super.didUpdateWidget(oldWidget);
    handleVisibilityChange(oldWidget.isVisible, widget.isVisible);
    // Flamingo already shown (cached) but screen just became visible → play audio directly
    if (!oldWidget.isVisible && widget.isVisible && hasShownFlamingo) {
      _scheduleAudioPlayback();
    }
  }

  void _scheduleAudioPlayback() {
    Future.delayed(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      final bloc = context.read<AnswerTheQuestionBloc>();
      final current = bloc.state;
      if (current is AnswerTheQuestionLoaded &&
          current.answerStatus == ATQAnswerStatus.none) {
        _lastPlayedIndex = current.currentItemIndex;
        bloc.add(PlayQuestionAudioATQ());
      }
    });
  }

  void _onFlamingoComplete() {
    handleFlamingoAnimationComplete();
    _scheduleAudioPlayback();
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

  Widget _buildImageContainer(AnswerTheQuestionLoaded state) {
    final borderRadius = BorderRadius.only(
      topLeft: Radius.circular(scaler.r(40)),
      topRight: Radius.circular(scaler.r(40)),
      bottomLeft: Radius.circular(scaler.r(20)),
      bottomRight: Radius.circular(scaler.r(20)),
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
          margin: EdgeInsets.fromLTRB(scaler.w(12), scaler.w(12), scaler.w(12), scaler.h(12)),
          decoration: BoxDecoration(
            color: const Color(0xFFE6F5FF),
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(scaler.r(28)),
              topRight: Radius.circular(scaler.r(28)),
              bottomLeft: Radius.circular(scaler.r(12)),
              bottomRight: Radius.circular(scaler.r(12)),
            ),
          ),
          child: state.currentItem.image != null
              ? ClipRRect(
                child: Image.network(
                  state.currentItem.image!,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => Center(
                    child: Icon(
                      Icons.broken_image,
                      size: scaler.s(48),
                      color: Colors.black26,
                    ),
                  ),
                ),
              )
              : const SizedBox.shrink(),
        ),
      ),
    );
  }

  Widget _buildQuestionCard(
    AnswerTheQuestionLoaded state,
    AnswerTheQuestionBloc bloc,
  ) {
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
                    bloc.add(PlayQuestionAudioATQ());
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      state.currentItem.question,
                      style: TextStyle(
                        fontSize: scaler.f(24),
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    if (state.currentItem.description != null &&
                        state.currentItem.description!.isNotEmpty)
                      Padding(
                        padding: EdgeInsets.only(top: scaler.h(4)),
                        child: Text(
                          state.currentItem.description!,
                          style: TextStyle(
                            fontSize: scaler.f(14),
                            fontWeight: FontWeight.w500,
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        // speech-bubble tail pointing down-left toward the flamingo
        Positioned(
          bottom: -scaler.h(19),
          left: scaler.w(60),
          child: CustomPaint(
            painter: _BubbleTailPainter(color: const Color(0xFF0098FA).withValues(alpha: 0.2)),
            size: Size(scaler.w(22), scaler.h(14)),
          ),
        ),
      ],
    );
  }

  Widget _buildAnswerContainer(AnswerTheQuestionLoaded state) {
    final hasAnswer =
        state.answerStatus != ATQAnswerStatus.none &&
        state.userAnswer.isNotEmpty;

    Widget content;

    if (hasAnswer) {
      const idleColor = Color(0xFF0098FA);
      const incorrectColor = Color(0xFFE05348);

      List<TextSpan> spans;
      final answerWords = state.currentItem.answer.split(RegExp(r'\s+'));

      if (state.answerStatus == ATQAnswerStatus.correct &&
          state.evaluationResult != null &&
          state.evaluationResult!.isNotEmpty) {
        spans = SpeechFeedbackHelper.buildSpeechFeedbackSpans(
          sentence: state.currentItem.answer,
          userAnswer: state.currentItem.answer,
          status: SpeechFeedbackStatus.correct,
          evaluationResult: state.evaluationResult,
        );
      } else if (state.answerStatus == ATQAnswerStatus.incorrect) {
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
        final isListening = state.microphoneState == ATQMicrophoneState.listening;
        final isProcessing = state.microphoneState == ATQMicrophoneState.processing;

        content = Transform.translate(
          offset: Offset(0, 0),
          child: Center(
            child: AnimatedOpacity(
              opacity: isProcessing ? 0.0 : 1.0,
              duration: const Duration(milliseconds: 250),
              child: VoiceVisualizer(
                scaler: scaler,
                dbStream: context.read<AnswerTheQuestionBloc>().dbLevelStream,
                isListening: isListening,
              ),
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
    AnswerTheQuestionLoaded state,
    AnswerTheQuestionBloc bloc,
  ) {
    Color backgroundColor;
    Widget iconChild;

    if (state.microphoneState == ATQMicrophoneState.processing) {
      backgroundColor = const Color(0xFFFFFFFF);
      iconChild = Center(
        child: CustomLoadingIndicator(
          width: scaler.w(80),
          height: scaler.h(80),
        ),
      );
    } else if (state.microphoneState == ATQMicrophoneState.listening) {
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
    if (state.isPlayingAudio) {
      labelText = 'Listen...';
    } else if (state.microphoneState == ATQMicrophoneState.processing) {
      labelText = 'Processing...';
    } else if (state.microphoneState == ATQMicrophoneState.listening) {
      labelText = 'Listening...';
    } else if (state.answerStatus == ATQAnswerStatus.incorrect) {
      labelText = 'Tap to retry';
    } else {
      labelText = 'Tap to say';
    }

    final micDisabled = state.isPlayingAudio;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTapDown: (_) {
            if (!micDisabled) {
              setState(() => _isMicPressed = true);
            }
          },
          onTapUp: (_) {
            setState(() => _isMicPressed = false);
          },
          onTapCancel: () {
            setState(() => _isMicPressed = false);
          },
          onTap: () {
            if (micDisabled) return;

            if (state.answerStatus == ATQAnswerStatus.incorrect) {
              bloc.add(RetryQuestionATQ());
            } else if (state.microphoneState == ATQMicrophoneState.idle &&
                state.answerStatus == ATQAnswerStatus.none) {
              bloc.add(StartListeningATQ());
            } else if (state.microphoneState == ATQMicrophoneState.listening) {
              bloc.add(StopListeningATQ());
            }
          },
          child: AnimatedScale(
            scale: _isMicPressed ? 1.12 : 1.0,
            duration: const Duration(milliseconds: 150),
            child: Opacity(
              opacity: micDisabled ? 0.4 : 1.0,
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

    final isMixMode = widget.gameData != null;

    final shouldShowFlamingo =
        isMixMode ? (!hasShownFlamingo && isVisible) : (!hasShownFlamingo);

    // Always call checkAndShowFlamingoOnLoad so markDataLoaded() is set.
    // This ensures handleVisibilityChange works correctly in mix mode where
    // isVisible starts as false and transitions to true later.
    if (!hasShownFlamingo) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !hasShownFlamingo) {
          checkAndShowFlamingoOnLoad(shouldShow: shouldShowFlamingo);
        }
      });
    }

    return FlamingoOverlay(
      soundAssetPath: 'assets/sounds/look-listen-and-answer-the-question.mp3',
      show: showFlamingo,
      onAnimationComplete: _onFlamingoComplete,
      child: Scaffold(
        backgroundColor: const Color(0xFFE6F5FF),
        appBar:
            widget.hideAppBar
                ? null
                : AppBar(
                  centerTitle: true,
                  title: Text(
                    widget.title ?? 'Answer the Question',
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
                        context.read<AnswerTheQuestionBloc>().add(
                          StopQuestionAudioATQ(),
                        );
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
                child: BlocConsumer<AnswerTheQuestionBloc, AnswerTheQuestionState>(
            listener: (context, state) {
              if (state is AnswerTheQuestionCompleted) {
                SoundService.stop();
                Navigator.of(
                  context,
                  rootNavigator: true,
                ).pushNamedAndRemoveUntil('/home', (route) => false);
                return;
              }
              if (state is AnswerTheQuestionLoaded) {
                if (state.answerStatus == ATQAnswerStatus.none) {
                  _isHandlingCorrect = false;
                }
                // Trigger audio playback for new questions (Q2+) after the
                // first one has already played via _scheduleAudioPlayback.
                // We delay 500ms to let SpeechScoreScreen finish disposing —
                // its CongratsOverlay calls SoundService.stop() in dispose(),
                // which would otherwise cut the new question's audio mid-playback.
                if (hasShownFlamingo &&
                    !showFlamingo &&
                    _lastPlayedIndex != -1 &&
                    _lastPlayedIndex != state.currentItemIndex &&
                    state.answerStatus == ATQAnswerStatus.none &&
                    !state.isPlayingAudio &&
                    isVisible) {
                  _lastPlayedIndex = state.currentItemIndex;
                  final bloc = context.read<AnswerTheQuestionBloc>();
                  Future.delayed(const Duration(milliseconds: 500), () {
                    if (!mounted) return;
                    final current = bloc.state;
                    if (current is AnswerTheQuestionLoaded &&
                        current.currentItemIndex == _lastPlayedIndex &&
                        current.answerStatus == ATQAnswerStatus.none) {
                      bloc.add(PlayQuestionAudioATQ());
                    }
                  });
                }
                if (state.answerStatus == ATQAnswerStatus.correct) {
                  final bloc = context.read<AnswerTheQuestionBloc>();
                  final nav = Navigator.of(context, rootNavigator: true);
                  final hostRoute = ModalRoute.of(context);
                  _handleCorrectAnswer(context, state, bloc, nav, hostRoute);
                }
              }
            },
            builder: (context, state) {
              if (state is AnswerTheQuestionLoading) {
                return _buildLoadingState();
              }

              if (state is AnswerTheQuestionError) {
                return _buildErrorState(state.message);
              }

              if (state is AnswerTheQuestionLoaded) {
                final bloc = context.read<AnswerTheQuestionBloc>();
                final isCorrect = state.answerStatus == ATQAnswerStatus.correct;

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
                          padding: EdgeInsets.symmetric(horizontal: scaler.w(12)),
                          child: _buildQuestionCard(state, bloc),
                        ),
                      ),
                      SizedBox(height: scaler.h(20)),
                      _buildAnswerContainer(state),
                      // const Spacer(),
                      SizedBox(
                        height: scaler.h(100),
                        child: Center(
                          child:
                              (showFlamingo || isCorrect)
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


