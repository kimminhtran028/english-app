import 'package:mingo_games/widgets/congrats_overlay.dart';
import 'package:flutter/material.dart';
import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mingo_games/web/net_image.dart';
import '../bloc/match_the_shadow_bloc.dart';
import '../bloc/match_the_shadow_event.dart';
import '../bloc/match_the_shadow_state.dart';
import '../model/match_the_shadow_model.dart';
import '../widgets/index.dart';
import '../mix/match_the_shadow_mix_adapter.dart';
import 'package:mingo_games/widgets/answer_bottom_buttons.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/widgets/streak_celebration_overlay.dart';
import 'package:mingo_games/widgets/flamingo_overlay.dart';
import 'package:mingo_games/utils/sound_service.dart';
import 'package:mingo_games/widgets/mixins/flamingo_mix_mode_mixin.dart';
import 'package:mingo_games/widgets/custom_close_button.dart';

class MatchTheShadowScreen extends StatelessWidget {
  const MatchTheShadowScreen({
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
          (context) => MatchTheShadowBloc(
            mixAdapter: MatchTheShadowMixAdapter(gameData: gameData),
          )..add(LoadMatchTheShadow()),
      child: _MatchTheShadowView(
        gameData: gameData,
        onComplete: onComplete,
        hideAppBar: hideAppBar,
        isVisible: isVisible,
        title: title,
      ),
    );
  }
}

class _MatchTheShadowView extends StatefulWidget {
  const _MatchTheShadowView({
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
  State<_MatchTheShadowView> createState() => _MatchTheShadowViewState();
}

class _MatchTheShadowViewState extends State<_MatchTheShadowView>
    with FlamingoMixModeMixin<_MatchTheShadowView> {
  Timer? _speakTimer;
  int? _lastSpokenQuestionIndex;
  late ScreenScaler scaler;
  bool _answersReady = false;
  int? _answersReadyQuestionIndex;
  bool _showCongratsOverlay = false;
  String? _pronunciationAudioUrl;
  late MatchTheShadowBloc _bloc;

  @override
  bool get isVisible => widget.isVisible;

  @override
  bool get isMixMode => widget.gameData != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bloc = context.read<MatchTheShadowBloc>();
  }

  void _cancelSpeakTimer() {
    _speakTimer?.cancel();
    _speakTimer = null;
  }

  void _scheduleDelayedSpeak(BuildContext context) {
    if (!_answersReady) return;
    if (!widget.isVisible) return;
    if (showFlamingo && !flamingoAnimationComplete) return;
    _cancelSpeakTimer();
    _speakTimer = Timer(const Duration(milliseconds: 200), () {
      if (!mounted) return;
      if (!widget.isVisible) return;
      if (showFlamingo && !flamingoAnimationComplete) return;
      _bloc.add(SpeakWord());
    });
  }

  void _resetAnswersReady(int questionIndex) {
    if (_answersReadyQuestionIndex != questionIndex) {
      _answersReadyQuestionIndex = questionIndex;
      _answersReady = false;
    }
  }

  void _handleAnswersRevealComplete(int questionIndex) {
    if (_answersReadyQuestionIndex == questionIndex && !_answersReady) {
      _answersReady = true;
      _scheduleDelayedSpeak(context);
    }
  }

  void _onFlamingoComplete() {
    handleFlamingoAnimationComplete();
    // Trigger speak after flamingo completes if answers are ready
    if (_answersReady) {
      _scheduleDelayedSpeak(context);
    }
  }

  @override
  void didUpdateWidget(_MatchTheShadowView oldWidget) {
    super.didUpdateWidget(oldWidget);
    handleVisibilityChange(oldWidget.isVisible, widget.isVisible);
    if (oldWidget.isVisible && !widget.isVisible) {
      _cancelSpeakTimer();
      SoundService.stopAll();
      _bloc.add(StopAudio());
    }
  }

  @override
  void dispose() {
    _cancelSpeakTimer();
    SoundService.stopAll();
    _bloc.add(StopAudio());
    super.dispose();
  }

  Widget _buildBody(MatchTheShadowLoaded state, BuildContext context) {
    // Wait for flamingo decision before rendering to avoid flash
    if (isMixMode && !hasShownFlamingo && state.currentQuestionIndex == 0) {
      // Trigger flamingo check in next frame, return loading for now
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !hasShownFlamingo) {
          checkAndShowFlamingoOnLoad(shouldShow: true);
        }
      });
      return const Center(child: SizedBox.shrink());
    }

    if (state.answerStatus == AnswerStatus.correct) {
      return Column(
        children: [
          Expanded(
            child: ShadowCorrectAnswerView(question: state.currentQuestion),
          ),
          _buildBottomActions(context, state),
        ],
      );
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 600),
      switchInCurve: Curves.easeInOutCubic,
      switchOutCurve: Curves.easeInOutCubic,
      transitionBuilder: (Widget child, Animation<double> animation) {
        return ScaleTransition(
          scale: animation,
          alignment: Alignment.center,
          child: FadeTransition(opacity: animation, child: child),
        );
      },
      child:
          showFlamingo && !flamingoAnimationComplete
              ? _buildFullScreenQuestion(state.currentQuestion)
              : SafeArea(
                key: const ValueKey('normal_layout'),
                child: Padding(
                  padding: scaler.pa(16),
                  child: Column(
                    children: [
                      SizedBox(height: scaler.h(12)),
                      // Padding(
                      //   padding: EdgeInsets.symmetric(horizontal: scaler.w(24)),
                      //   child: Text(
                      //     'Choose the shape to match the shadow on the left',
                      //     textAlign: TextAlign.center,
                      //     style: TextStyle(
                      //       fontSize: scaler.f(16),
                      //       fontWeight: FontWeight.w400,
                      //       color: const Color(0xFF2E2E2E),
                      //     ),
                      //   ),
                      // ),
                      // SizedBox(height: scaler.h(12)),
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: scaler.w(24),
                            vertical: scaler.h(8),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                flex: 5,
                                child: Align(
                                  alignment: Alignment.center,
                                  child: _buildQuestionImageCard(
                                    state.currentQuestion,
                                  ),
                                ),
                              ),
                              SizedBox(width: scaler.w(8)),
                              // Hide answer section when flamingo animation is playing
                              if (!(showFlamingo && !flamingoAnimationComplete))
                                Expanded(
                                  flex: 5,
                                  child: Align(
                                    alignment: Alignment.bottomCenter,
                                    child: ShadowOptionsList(
                                      question: state.currentQuestion,
                                      answerStatus: state.answerStatus,
                                      selectedOption: state.selectedOption,
                                      onAnswerSelected: (int index) {
                                        context.read<MatchTheShadowBloc>().add(
                                          SelectAnswer(index),
                                        );
                                      },
                                      onRevealComplete:
                                          () => _handleAnswersRevealComplete(
                                            state.currentQuestionIndex,
                                          ),
                                      shouldAutoPlay: widget.isVisible,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      // Hide bottom actions when flamingo animation is playing
                      if (!(showFlamingo && flamingoAnimationComplete))
                        _buildBottomActions(context, state),
                    ],
                  ),
                ),
              ),
    );
  }

  Widget _buildFullScreenQuestion(WordQuestion question) {
    Widget child;
    final path = question.questionImagePath;
    if (path.startsWith('http')) {
      child = CachedNetworkImage(
        imageUrl: path,
        fit: BoxFit.contain,
        placeholder: (context, url) => const SizedBox.shrink(),
        errorWidget:
            (context, url, error) =>
                const Icon(Icons.broken_image, color: Colors.orange),
      );
    } else {
      child = Image.asset(
        path,
        fit: BoxFit.contain,
        errorBuilder:
            (context, error, stackTrace) =>
                const Icon(Icons.broken_image, color: Colors.orange),
      );
    }

    return Container(
      key: const ValueKey('full_screen'),
      width: double.infinity,
      height: double.infinity,
      padding: EdgeInsets.all(scaler.s(24)),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Padding(
          //   padding: EdgeInsets.symmetric(horizontal: scaler.w(24)),
          //   child: Text(
          //     'Choose the shape to match the shadow on the left',
          //     textAlign: TextAlign.center,
          //     style: TextStyle(
          //       fontSize: scaler.f(16),
          //       fontWeight: FontWeight.w400,
          //       color: const Color(0xFF2E2E2E),
          //     ),
          //   ),
          // ),
          // SizedBox(height: scaler.h(20)),
          Expanded(
            child: Center(child: Transform.scale(scale: 0.7, child: child)),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionImageCard(WordQuestion question) {
    Widget child;
    final path = question.questionImagePath;
    if (path.startsWith('http')) {
      child = CachedNetworkImage(
        imageUrl: path,
        fit: BoxFit.contain,
        placeholder: (context, url) => const SizedBox.shrink(),
        errorWidget:
            (context, url, error) =>
                const Icon(Icons.broken_image, color: Colors.orange),
      );
    } else {
      child = Image.asset(
        path,
        fit: BoxFit.contain,
        errorBuilder:
            (context, error, stackTrace) =>
                const Icon(Icons.broken_image, color: Colors.orange),
      );
    }

    return CustomPaint(
      painter: DashedBorderPainter(
        color: Colors.grey.shade300,
        strokeWidth: scaler.s(4),
        borderRadius: scaler.r(12),
      ),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(scaler.r(12)),
        ),
        padding: EdgeInsets.all(scaler.s(24)),
        child: Center(child: child),
      ),
    );
  }

  Widget _buildBottomActions(BuildContext context, MatchTheShadowLoaded state) {
    if (state.answerStatus == AnswerStatus.correct) {
      return const SizedBox.shrink();
    }
    final bloc = context.read<MatchTheShadowBloc>();
    return SizedBox(
      height: scaler.h(70),
      child: Align(
        alignment: Alignment.center,
        child: AnswerBottomButtons<AnswerStatus>(
          answerStatus: state.answerStatus,
          isCorrect: (s) => s == AnswerStatus.correct,
          isWrong: (s) => s == AnswerStatus.wrong,
          onNextQuestion: () => bloc.add(NextQuestion()),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    scaler = ScreenScaler(context);
    final child = CongratsOverlay(
      show: _showCongratsOverlay,
      pronunciationAudioUrl: _pronunciationAudioUrl,
      onAnimationComplete: () {
        _bloc.add(CongratsOverlayComplete());
        setState(() {
          _showCongratsOverlay = false;
          _pronunciationAudioUrl = null;
        });
      },
      child: FlamingoOverlay(
        soundAssetPath: 'sounds/match-the-shadow.mp3',
        show: showFlamingo,
        onAnimationComplete: _onFlamingoComplete,
        child: BlocListener<MatchTheShadowBloc, MatchTheShadowState>(
          listenWhen: (previous, current) {
            if (previous is MatchTheShadowLoaded &&
                current is MatchTheShadowLoaded) {
              return previous.answerStatus != current.answerStatus ||
                  previous.showCongrats != current.showCongrats;
            }
            return true;
          },
          listener: (context, state) {
            if (state is MatchTheShadowCompleted) {
              _cancelSpeakTimer();
              SoundService.stopAll();
              _bloc.add(StopAudio());
              if (widget.onComplete != null) {
                widget.onComplete!();
              } else {
                Navigator.of(
                  context,
                ).pushNamedAndRemoveUntil('/home', (route) => false);
              }
            }
            if (state is MatchTheShadowLoaded) {
              if (state.showCongrats) {
                _cancelSpeakTimer();
                setState(() {
                  _pronunciationAudioUrl = state.selectedOption?.audio;
                  _showCongratsOverlay = true;
                });
              }
              final shouldShowFlamingo =
                  isMixMode
                      ? !hasShownFlamingo
                      : (!hasShownFlamingo &&
                          state.answerStatus == AnswerStatus.playing &&
                          state.currentQuestionIndex == 0);

              checkAndShowFlamingoOnLoad(shouldShow: shouldShowFlamingo);
              if (state.answerStatus == AnswerStatus.playing &&
                  state.selectedOption == null) {
                if (_lastSpokenQuestionIndex != state.currentQuestionIndex) {
                  _lastSpokenQuestionIndex = state.currentQuestionIndex;
                  _resetAnswersReady(state.currentQuestionIndex);
                }
              } else {
                _cancelSpeakTimer();
              }
            } else {
              _cancelSpeakTimer();
            }
          },
          child: BlocBuilder<MatchTheShadowBloc, MatchTheShadowState>(
            builder: (context, state) {
              if (state is MatchTheShadowLoading) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }

              if (state is MatchTheShadowError) {
                return Scaffold(
                  backgroundColor: const Color(0xFFFFFFFF),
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
                                  _bloc.add(StopAudio());
                                  Navigator.of(context).pushNamedAndRemoveUntil(
                                    '/home',
                                    (route) => false,
                                  );
                                },
                              ),
                            ),
                            title: Text(
                              widget.title ?? 'Match the Shadow',
                              style: TextStyle(
                                fontSize: scaler.f(20),
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF2EABFB),
                              ),
                            ),
                            iconTheme: const IconThemeData(
                              color: Color(0xFF2E2E2E),
                            ),
                          ),
                  body: Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: scaler.w(24)),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Image.asset(
                            'assets/images/empty-state.png',
                            width: scaler.w(200),
                            height: scaler.h(200),
                          ),
                          SizedBox(height: scaler.h(32)),
                          Text(
                            'No questions available',
                            style: TextStyle(
                              fontSize: scaler.f(18),
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF2E2E2E),
                            ),
                          ),
                          SizedBox(height: scaler.h(8)),
                          Text(
                            'Please try again later',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: scaler.f(14),
                              fontWeight: FontWeight.w400,
                              color: const Color(0xFF6C737F),
                            ),
                          ),
                          SizedBox(height: scaler.h(32)),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed:
                                  () => context.read<MatchTheShadowBloc>().add(
                                    LoadMatchTheShadow(),
                                  ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF2EABFB),
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    scaler.r(24),
                                  ),
                                ),
                                padding: EdgeInsets.symmetric(
                                  vertical: scaler.h(14),
                                ),
                              ),
                              child: Text(
                                'Retry',
                                style: TextStyle(
                                  fontSize: scaler.f(16),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }

              if (state is! MatchTheShadowLoaded) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }

              return Scaffold(
                backgroundColor: const Color(0xFFFFFFFF),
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
                                _bloc.add(StopAudio());
                                Navigator.of(context).pushNamedAndRemoveUntil(
                                  '/home',
                                  (route) => false,
                                );
                              },
                            ),
                          ),
                          title: Text(
                            widget.title ?? 'Match the Shadow',
                            style: TextStyle(
                              fontSize: scaler.f(20),
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF2EABFB),
                            ),
                          ),
                          iconTheme: const IconThemeData(
                            color: Color(0xFF0098FA),
                          ),
                        ),
                body: _buildBody(state, context),
              );
            },
          ),
        ),
      ),
    );

    return isMixMode ? child : StreakCelebrationOverlay(child: child);
  }
}

class DashedBorderPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double borderRadius;
  final double dashWidth;
  final double dashSpace;

  DashedBorderPainter({
    required this.color,
    required this.strokeWidth,
    required this.borderRadius,
    this.dashWidth = 5,
    this.dashSpace = 5,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = color
          ..strokeWidth = strokeWidth
          ..style = PaintingStyle.stroke;

    final path = _createRoundedRectPath(
      Rect.fromLTWH(0, 0, size.width, size.height),
      borderRadius,
    );

    _drawDashedPath(canvas, path, paint);
  }

  Path _createRoundedRectPath(Rect rect, double radius) {
    return Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
  }

  void _drawDashedPath(Canvas canvas, Path path, Paint paint) {
    final pathMetrics = path.computeMetrics();
    for (var pathMetric in pathMetrics) {
      var distance = 0.0;
      while (distance < pathMetric.length) {
        final length = distance + dashWidth;
        if (length <= pathMetric.length) {
          final extractPath = pathMetric.extractPath(
            distance,
            distance + dashWidth,
          );
          canvas.drawPath(extractPath, paint);
        } else {
          final extractPath = pathMetric.extractPath(
            distance,
            pathMetric.length,
          );
          canvas.drawPath(extractPath, paint);
        }
        distance += dashWidth + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(DashedBorderPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.borderRadius != borderRadius;
  }
}
