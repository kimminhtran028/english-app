import 'package:mingo_games/widgets/congrats_overlay.dart';
import 'package:flutter/material.dart';
import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/match_the_picture_bloc.dart';
import '../bloc/match_the_picture_event.dart';
import '../bloc/match_the_picture_state.dart';
import '../model/match_the_picture_model.dart';
import '../mix/match_the_picture_mix_adapter.dart';
import '../widgets/index.dart';
import 'package:mingo_games/widgets/phonetic_speaker.dart';
import 'package:mingo_games/l10n/l10n_extension.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/widgets/streak_celebration_overlay.dart';
import 'package:mingo_games/widgets/flamingo_overlay.dart';
import 'package:mingo_games/utils/sound_service.dart';
import 'package:mingo_games/widgets/mixins/flamingo_mix_mode_mixin.dart';
import 'package:mingo_games/widgets/custom_close_button.dart';

class MatchThePictureScreen extends StatelessWidget {
  const MatchThePictureScreen({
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
          (context) => MatchThePictureBloc(
            mixAdapter: MatchThePictureMixAdapter(gameData: gameData),
          )..add(LoadMatchThePicture()),
      child: _MatchThePictureView(
        gameData: gameData,
        onComplete: onComplete,
        hideAppBar: hideAppBar,
        isVisible: isVisible,
        title: title,
      ),
    );
  }
}

class _MatchThePictureView extends StatefulWidget {
  const _MatchThePictureView({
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
  State<_MatchThePictureView> createState() => _MatchThePictureViewState();
}

class _MatchThePictureViewState extends State<_MatchThePictureView>
    with FlamingoMixModeMixin<_MatchThePictureView> {
  Timer? _speakTimer;
  int? _lastSpokenQuestionIndex;
  late ScreenScaler scaler;
  bool _answersReady = false;
  int? _answersReadyQuestionIndex;
  bool _showCongratsOverlay = false;
  String? _pronunciationAudioUrl;
  late MatchThePictureBloc _bloc;

  @override
  bool get isVisible => widget.isVisible;

  @override
  bool get isMixMode => widget.gameData != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bloc = context.read<MatchThePictureBloc>();
  }

  void _cancelSpeakTimer() {
    _speakTimer?.cancel();
    _speakTimer = null;
  }

  void _scheduleDelayedSpeak(BuildContext context) {
    if (!_answersReady) return;
    if (!widget.isVisible) return; // Don't speak when not visible
    _cancelSpeakTimer();
    _speakTimer = Timer(const Duration(milliseconds: 200), () {
      if (!mounted) return;
      if (!widget.isVisible) return; // Check again before speaking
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

  Widget _buildAnswerArea(BuildContext context, MatchThePictureLoaded state) {
    if (state.answerStatus == AnswerStatus.correct) {
      return CorrectAnswerView(
        question: state.currentQuestion,
        selectedOption: state.selectedOption!,
      );
    } else {
      if (showFlamingo && !flamingoAnimationComplete) {
        return const SizedBox.shrink();
      }
      _resetAnswersReady(state.currentQuestionIndex);
      return AnswerGrid(
        question: state.currentQuestion,
        answerStatus: state.answerStatus,
        selectedOption: state.selectedOption,
        isVisible: widget.isVisible,
        onAnswerSelected: (int index) {
          context.read<MatchThePictureBloc>().add(SelectAnswer(index));
        },
        onRevealComplete:
            () => _handleAnswersRevealComplete(state.currentQuestionIndex),
      );
    }
  }

  @override
  void didUpdateWidget(_MatchThePictureView oldWidget) {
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
        soundAssetPath: 'sounds/match-the-picture.mp3',
        show: showFlamingo,
        onAnimationComplete: handleFlamingoAnimationComplete,
        child: BlocListener<MatchThePictureBloc, MatchThePictureState>(
          listenWhen: (previous, current) {
            if (previous is MatchThePictureLoaded &&
                current is MatchThePictureLoaded) {
              return previous.answerStatus != current.answerStatus;
            }
            return true;
          },
          listener: (context, state) {
            if (state is MatchThePictureCompleted) {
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
            if (state is MatchThePictureLoaded) {
              if (state.answerStatus == AnswerStatus.correct) {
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
          child: BlocBuilder<MatchThePictureBloc, MatchThePictureState>(
            builder: (context, state) {
              if (state is MatchThePictureLoading) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }

              if (state is MatchThePictureError) {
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
                              widget.title ?? 'Match the Picture',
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
                                  () => context.read<MatchThePictureBloc>().add(
                                    LoadMatchThePicture(),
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

              if (state is! MatchThePictureLoaded) {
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
                            widget.title ??
                                context.l10n.match_the_picture_title,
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
                body: SafeArea(
                  child: Padding(
                    padding: scaler.pa(16),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.start,
                      children: [
                        SizedBox(height: scaler.h(40)),
                        if (state.answerStatus != AnswerStatus.correct) ...[
                          Column(
                            children: [
                              Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: scaler.w(20),
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    state.currentQuestion.word,
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: scaler.f(80),
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF2E2E2E),
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(height: scaler.h(10)),
                              PhoneticSpeaker(
                                phonetic: state.currentQuestion.phonetic,
                                enabled:
                                    state.answerStatus ==
                                        AnswerStatus.playing &&
                                    !(showFlamingo &&
                                        !flamingoAnimationComplete),
                                onTap: () {
                                  if (state.answerStatus !=
                                      AnswerStatus.playing) {
                                    return;
                                  }
                                  if (showFlamingo &&
                                      !flamingoAnimationComplete) {
                                    return;
                                  }
                                  _bloc.add(SpeakWord());
                                },
                              ),
                            ],
                          ),
                          SizedBox(height: scaler.h(20)),
                        ],
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(bottom: scaler.h(16)),
                            child: _buildAnswerArea(context, state),
                          ),
                        ),
                        // if (state.answerStatus != AnswerStatus.correct)
                        //   SizedBox(
                        //     height: scaler.h(70),
                        //     child: Align(
                        //       alignment: Alignment.center,
                        //       child: AnswerBottomButtons<AnswerStatus>(
                        //         answerStatus: state.answerStatus,
                        //         isCorrect: (s) => s == AnswerStatus.correct,
                        //         isWrong: (s) => s == AnswerStatus.wrong,
                        //         onNextQuestion:
                        //             () => context.read<MatchThePictureBloc>().add(
                        //               NextQuestion(),
                        //             ),
                        //       ),
                        //     ),
                        //   ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );

    return isMixMode ? child : StreakCelebrationOverlay(child: child);
  }
}
