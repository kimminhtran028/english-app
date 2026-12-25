import 'package:mingo_games/widgets/congrats_overlay.dart';
import 'package:flutter/material.dart';
import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../bloc/spot_the_difference_bloc.dart';
import '../bloc/spot_the_difference_event.dart';
import '../bloc/spot_the_difference_state.dart';
import '../model/spot_the_difference_model.dart';
import '../mix/spot_the_difference_mix_adapter.dart';
import '../widgets/index.dart';
import 'package:mingo_games/l10n/l10n_extension.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/widgets/streak_celebration_overlay.dart';
import 'package:mingo_games/widgets/flamingo_overlay.dart';
import 'package:mingo_games/utils/sound_service.dart';
import 'package:mingo_games/widgets/mixins/flamingo_mix_mode_mixin.dart';
import 'package:mingo_games/widgets/custom_close_button.dart';

class SpotTheDifferenceScreen extends StatelessWidget {
  const SpotTheDifferenceScreen({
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
          (context) => SpotTheDifferenceBloc(
            mixAdapter: SpotTheDifferenceMixAdapter(gameData: gameData),
          )..add(LoadSpotTheDifference()),
      child: _SpotTheDifferenceView(
        gameData: gameData,
        onComplete: onComplete,
        hideAppBar: hideAppBar,
        isVisible: isVisible,
        title: title,
      ),
    );
  }
}

class _SpotTheDifferenceView extends StatefulWidget {
  const _SpotTheDifferenceView({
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
  State<_SpotTheDifferenceView> createState() => _SpotTheDifferenceViewState();
}

class _SpotTheDifferenceViewState extends State<_SpotTheDifferenceView>
    with FlamingoMixModeMixin<_SpotTheDifferenceView> {
  Timer? _speakTimer;
  int? _lastSpokenQuestionIndex;
  late ScreenScaler scaler;
  bool _answersReady = false;
  int? _answersReadyQuestionIndex;
  bool _showCongratsOverlay = false;
  String? _pronunciationAudioUrl;
  late SpotTheDifferenceBloc _bloc;

  @override
  bool get isVisible => widget.isVisible;

  @override
  bool get isMixMode => widget.gameData != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bloc = context.read<SpotTheDifferenceBloc>();
  }

  void _cancelSpeakTimer() {
    _speakTimer?.cancel();
    _speakTimer = null;
  }

  void _scheduleDelayedSpeak(BuildContext context) {
    if (!_answersReady) return;
    _cancelSpeakTimer();
    _speakTimer = Timer(const Duration(milliseconds: 200), () {
      if (!mounted) return;
      if (!widget.isVisible) return;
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
  void didUpdateWidget(_SpotTheDifferenceView oldWidget) {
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

  Widget _buildQuestionCard(
    ScreenScaler scaler,
    SpotTheDifferenceLoaded state,
  ) {
    final isCorrect = state.answerStatus == AnswerStatus.correct;
    final bgColor =
        isCorrect ? const Color(0xFF6AD2A1) : const Color(0xFF5EBEFC);
    final shadowColor = const Color(0xFFA4D8FF);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: double.infinity,
      height: 250,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(scaler.r(24)),
        boxShadow: [
          BoxShadow(
            color: shadowColor,
            offset: const Offset(6, 5),
            blurRadius: 0.1,
            spreadRadius: 0,
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Static light behind text — clipped to card shape
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(scaler.r(24)),
              child: IgnorePointer(
                child: Transform.scale(
                  scale: 3,
                  child: SvgPicture.asset(
                    'assets/images/light.svg',
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
          ),
          // Word text — NOT clipped so descenders are fully visible
          Padding(
            padding: EdgeInsets.symmetric(vertical: scaler.h(30)),
            child: Text(
              state.currentQuestion.word,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: scaler.f(150),
                fontWeight: FontWeight.bold,
                color: Colors.white,
                height: -0.1,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnswerArea(BuildContext context, SpotTheDifferenceLoaded state) {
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
        context.read<SpotTheDifferenceBloc>().add(SelectAnswer(index));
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
        context.read<SpotTheDifferenceBloc>().add(CongratsOverlayComplete());
        setState(() {
          _showCongratsOverlay = false;
          _pronunciationAudioUrl = null;
        });
      },
      child: FlamingoOverlay(
        soundAssetPath: 'sounds/spot-the-difference.mp3',
        show: showFlamingo,
        onAnimationComplete: handleFlamingoAnimationComplete,
        child: BlocListener<SpotTheDifferenceBloc, SpotTheDifferenceState>(
          listenWhen: (previous, current) {
            if (previous is SpotTheDifferenceLoaded &&
                current is SpotTheDifferenceLoaded) {
              return previous.answerStatus != current.answerStatus;
            }
            return true;
          },
          listener: (context, state) {
            if (state is SpotTheDifferenceCompleted) {
              _cancelSpeakTimer();
              SoundService.stopAll();
              if (widget.onComplete != null) {
                widget.onComplete!();
              } else {
                Navigator.of(
                  context,
                ).pushNamedAndRemoveUntil('/home', (route) => false);
              }
            }
            if (state is SpotTheDifferenceLoaded) {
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
          child: BlocBuilder<SpotTheDifferenceBloc, SpotTheDifferenceState>(
            builder: (context, state) {
              if (state is SpotTheDifferenceLoading) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }

              if (state is SpotTheDifferenceError) {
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
                              widget.title ?? 'Spot the Difference',
                              style: TextStyle(
                                fontSize: scaler.f(20),
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF2EABFB),
                              ),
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
                                  () => context
                                      .read<SpotTheDifferenceBloc>()
                                      .add(LoadSpotTheDifference()),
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

              if (state is! SpotTheDifferenceLoaded) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }

              return Scaffold(
                backgroundColor: const Color(0xFFC2E6FE),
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
                            widget.title ?? 'Spot the Difference',
                            style: TextStyle(
                              fontSize: scaler.f(20),
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF2EABFB),
                            ),
                          ),
                        ),
                body: SafeArea(
                  bottom: false,
                  child: Container(
                    width: double.infinity,
                    height: double.infinity,
                    decoration: BoxDecoration(color: const Color(0xFFC2E6FE)),
                    child: Column(
                      children: [
                        SizedBox(height: scaler.h(50)),
                        // Question card + speaker button floating above it
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: scaler.w(16),
                                vertical: scaler.h(16),
                              ),
                              child: _buildQuestionCard(scaler, state),
                            ),
                            // Cloud left — just above the card top
                            Positioned(
                              top: scaler.h(-5) - scaler.h(28),
                              left: scaler.w(30),
                              child: IgnorePointer(
                                child: Transform.rotate(
                                  angle: -0.21, // ~-12 degrees
                                  child: SvgPicture.asset(
                                    'assets/images/cloud.svg',
                                    width: scaler.w(60),
                                  ),
                                ),
                              ),
                            ),
                            // Cloud right — mirrored, just above the card top
                            Positioned(
                              top: scaler.h(0) - scaler.h(22),
                              right: scaler.w(30),
                              child: IgnorePointer(
                                child: Transform.rotate(
                                  angle: 0.21, // ~+12 degrees
                                  child: Transform.flip(
                                    flipX: true,
                                    child: SvgPicture.asset(
                                      'assets/images/cloud.svg',
                                      width: scaler.w(50),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            // Speaker button: centered, half above the card top
                            Positioned(
                              top: scaler.h(16) - scaler.w(22),
                              left: 0,
                              right: 0,
                              child: Center(
                                child: GestureDetector(
                                  onTap: () {
                                    if (showFlamingo &&
                                        !flamingoAnimationComplete) {
                                      return;
                                    }
                                    if (state.answerStatus !=
                                        AnswerStatus.playing) {
                                      return;
                                    }
                                    context.read<SpotTheDifferenceBloc>().add(
                                      SpeakWord(),
                                    );
                                  },
                                  child: Container(
                                    width: scaler.w(44),
                                    height: scaler.w(44),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.9,
                                      ),
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: 0.12,
                                          ),
                                          blurRadius: 8,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Icon(
                                      Icons.volume_up_rounded,
                                      color: const Color(0xFF1A3A5C),
                                      size: scaler.s(24),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: scaler.h(30)),
                        if (!showFlamingo) ...[
                          Expanded(
                            child: Container(
                              padding: EdgeInsets.all(scaler.w(24)),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.only(
                                  topLeft: Radius.circular(scaler.r(24)),
                                  topRight: Radius.circular(scaler.r(24)),
                                ),
                                color: const Color(0xFFFFFFFF).withAlpha(83),
                              ),
                              child: _buildAnswerArea(context, state),
                            ),
                          ),
                        ],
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
