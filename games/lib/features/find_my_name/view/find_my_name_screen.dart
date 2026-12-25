import 'package:mingo_games/widgets/congrats_overlay.dart';
import 'package:flutter/material.dart';
import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/find_my_name_bloc.dart';
import '../bloc/find_my_name_event.dart';
import '../bloc/find_my_name_state.dart';
import '../model/find_my_name_model.dart';
import '../mix/find_my_name_mix_adapter.dart';
import '../widgets/index.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/web/net_image.dart';
import 'package:mingo_games/widgets/streak_celebration_overlay.dart';
import 'package:mingo_games/widgets/flamingo_overlay.dart';
import 'package:mingo_games/utils/sound_service.dart';
import 'package:mingo_games/widgets/mixins/flamingo_mix_mode_mixin.dart';
import 'package:mingo_games/widgets/custom_close_button.dart';

class FindMyNameScreen extends StatelessWidget {
  final Map<String, dynamic>? gameData;
  final VoidCallback? onComplete;
  final bool hideAppBar;
  final bool isVisible;
  final String? title;

  const FindMyNameScreen({
    super.key,
    this.gameData,
    this.onComplete,
    this.hideAppBar = false,
    this.isVisible = true,
    this.title,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create:
          (context) => FindMyNameBloc(
            mixAdapter: FindMyNameMixAdapter(gameData: gameData),
          )..add(LoadFindMyName()),
      child: _FindMyNameView(
        gameData: gameData,
        onComplete: onComplete,
        hideAppBar: hideAppBar,
        isVisible: isVisible,
        title: title,
      ),
    );
  }
}

class _FindMyNameView extends StatefulWidget {
  const _FindMyNameView({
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
  State<_FindMyNameView> createState() => _FindMyNameViewState();
}

class _FindMyNameViewState extends State<_FindMyNameView>
    with FlamingoMixModeMixin<_FindMyNameView> {
  Timer? _speakTimer;
  int? _lastSpokenQuestionIndex;
  late ScreenScaler scaler;
  bool _answersReady = false;
  int? _answersReadyQuestionIndex;
  bool _showCongratsOverlay = false;
  String? _pronunciationAudioUrl;
  late FindMyNameBloc _bloc;

  @override
  bool get isVisible => widget.isVisible;

  @override
  bool get isMixMode => widget.gameData != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bloc = context.read<FindMyNameBloc>();
  }

  void _cancelSpeakTimer() {
    _speakTimer?.cancel();
    _speakTimer = null;
  }

  void _scheduleDelayedSpeak(BuildContext context) {
    if (!_answersReady) return;
    if (!widget.isVisible) return; // Don't speak when not visible
    _cancelSpeakTimer();
    _speakTimer = Timer(const Duration(milliseconds: 400), () {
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

  @override
  void didUpdateWidget(_FindMyNameView oldWidget) {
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
    if (!isMixMode) {
      SoundService.stopAll();
      _bloc.add(StopAudio());
    }
    super.dispose();
  }

  Widget _buildQuestionImage(BuildContext context, FindMyNameLoaded state) {
    return SizedBox(
      width: scaler.w(250),
      height: scaler.w(250),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(scaler.r(30)),
        child: CachedNetworkImage(
          imageUrl: state.currentQuestion.imagePath,
          fit: BoxFit.cover,
          errorWidget:
              (context, url, error) =>
                  const Icon(Icons.error, color: Colors.orange),
        ),
      ),
    );
  }

  Widget _buildAnswerArea(BuildContext context, FindMyNameLoaded state) {
    if (showFlamingo && !flamingoAnimationComplete) {
      return const SizedBox.shrink();
    }
    _resetAnswersReady(state.currentQuestionIndex);
    return AnswerList(
      question: state.currentQuestion,
      answerStatus: state.answerStatus,
      selectedOption: state.selectedOption,
      shouldAutoPlay: widget.isVisible,
      onAnswerSelected: (int index) {
        context.read<FindMyNameBloc>().add(SelectAnswer(index));
      },
      onRevealComplete:
          () => _handleAnswersRevealComplete(state.currentQuestionIndex),
    );
  }

  @override
  Widget build(BuildContext context) {
    scaler = ScreenScaler(context);
    final isMixMode = widget.gameData != null;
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
        soundAssetPath: 'sounds/find-my-name.mp3',
        show: showFlamingo,
        onAnimationComplete: handleFlamingoAnimationComplete,
        child: BlocListener<FindMyNameBloc, FindMyNameState>(
          listenWhen: (previous, current) {
            if (previous is FindMyNameLoaded && current is FindMyNameLoaded) {
              return previous.answerStatus != current.answerStatus;
            }
            return true;
          },
          listener: (context, state) {
            if (state is FindMyNameCompleted) {
              _cancelSpeakTimer();
              SoundService.stopAll();
              _bloc.add(StopAudio());

              // In mix mode, call onComplete immediately (no flamingo animation)
              // In standalone mode, navigate to home
              if (widget.onComplete != null) {
                widget.onComplete!();
              } else {
                // Standalone mode - navigate immediately
                Navigator.of(
                  context,
                ).pushNamedAndRemoveUntil('/home', (route) => false);
              }
            }
            if (state is FindMyNameLoaded) {
              if (state.answerStatus == AnswerStatus.correct) {
                _cancelSpeakTimer();
                setState(() {
                  _pronunciationAudioUrl = state.selectedOption?.audio;
                  _showCongratsOverlay = true;
                });
              }
              // Show flamingo overlay on first load
              // In mix mode, show immediately; in standalone mode, only at first question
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
          child: BlocBuilder<FindMyNameBloc, FindMyNameState>(
            builder: (context, state) {
              if (state is FindMyNameLoading) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }

              if (state is FindMyNameError) {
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
                              widget.title ?? 'Find My Name',
                              style: TextStyle(
                                fontSize: scaler.f(20),
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF2EABFB),
                              ),
                            ),
                            iconTheme: const IconThemeData(
                              color: Color(0xFF2EABFB),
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
                                  () => context.read<FindMyNameBloc>().add(
                                    LoadFindMyName(),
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

              if (state is! FindMyNameLoaded) {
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
                            widget.title ?? 'Find My Name',
                            style: TextStyle(
                              fontSize: scaler.f(20),
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF2EABFB),
                            ),
                          ),
                          iconTheme: const IconThemeData(
                            color: Color(0xFF2EABFB),
                          ),
                        ),
                body: Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      vertical: scaler.h(8),
                      horizontal: scaler.w(20),
                    ),
                    child: Column(
                      children: [
                        SizedBox(height: scaler.h(20)),
                        _buildQuestionImage(context, state),
                        SizedBox(height: scaler.h(100)),
                        Expanded(child: _buildAnswerArea(context, state)),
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
