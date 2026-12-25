import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/lets_count_bloc.dart';
import '../bloc/lets_count_event.dart';
import '../bloc/lets_count_state.dart';
import '../model/lets_count_model.dart';
import '../mix/lets_count_mix_adapter.dart';
import '../widgets/index.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/widgets/streak_celebration_overlay.dart';
import 'package:mingo_games/widgets/flamingo_overlay.dart';
import 'package:mingo_games/widgets/congrats_overlay.dart';
import 'package:mingo_games/utils/sound_service.dart';
import 'package:mingo_games/widgets/mixins/flamingo_mix_mode_mixin.dart';
import 'package:mingo_games/widgets/custom_close_button.dart';

class LetsCountScreen extends StatelessWidget {
  const LetsCountScreen({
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
              LetsCountBloc(mixAdapter: LetsCountMixAdapter(gameData: gameData))
                ..add(LoadLetsCount()),
      child: _LetsCountView(
        gameData: gameData,
        onComplete: onComplete,
        hideAppBar: hideAppBar,
        isVisible: isVisible,
        title: title,
      ),
    );
  }
}

class _LetsCountView extends StatefulWidget {
  const _LetsCountView({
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
  State<_LetsCountView> createState() => _LetsCountViewState();
}

class _LetsCountViewState extends State<_LetsCountView>
    with FlamingoMixModeMixin<_LetsCountView> {
  late ScreenScaler scaler;

  /// Held so that dispose() can still reach the bloc: by then the element is
  /// deactivated and looking an ancestor up through context is unsafe.
  late LetsCountBloc _bloc;
  bool _questionAnimationComplete = false;
  String _lastQuestionKey = '';
  bool _canShowQuestion = true;
  bool _showCongratsOverlay = false;
  String? _pronunciationAudioUrl;

  @override
  bool get isVisible => widget.isVisible;

  @override
  bool get isMixMode => widget.gameData != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bloc = context.read<LetsCountBloc>();
  }

  Widget _buildFullScreenQuestion(BuildContext context, LetsCountLoaded state) {
    return Container(
      key: const ValueKey('full_screen'),
      width: double.infinity,
      height: double.infinity,
      decoration: const BoxDecoration(color: Color(0xFFE6F5FF)),
      child: Padding(
        padding: EdgeInsets.all(scaler.w(24)),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Padding(
            //   padding: EdgeInsets.symmetric(
            //     horizontal: scaler.w(20),
            //     vertical: scaler.h(12),
            //   ),
            //   child: _buildHintText(),
            // ),
            // SizedBox(height: scaler.h(50)),
            Expanded(
              child: Center(
                child: Transform.scale(
                  scale: 0.5,
                  child: StarsGrid(
                    count: state.currentQuestion.itemCount,
                    imagePath: state.currentQuestion.questionImagePath,
                    shouldAutoPlay:
                        false, // Don't auto play during flamingo animation
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuestionImage(BuildContext context, LetsCountLoaded state) {
    // Don't show question image until delay after flamingo animation completes
    if (!_canShowQuestion) {
      return Container(
        width: double.infinity,
        height: scaler.h(300),
        decoration: const BoxDecoration(color: Color(0xFFE6F5FF)),
      );
    }

    return Container(
      width: double.infinity,
      height: scaler.h(300),
      decoration: const BoxDecoration(color: Color(0xFFE6F5FF)),
      child: Padding(
        padding: EdgeInsets.all(scaler.w(24)),
        child: Center(
          child: StarsGrid(
            count: state.currentQuestion.itemCount,
            imagePath: state.currentQuestion.questionImagePath,
            shouldAutoPlay: widget.isVisible && _canShowQuestion,
            onAnimationComplete: () {
              if (mounted) {
                setState(() {
                  _questionAnimationComplete = true;
                });
              }
            },
          ),
        ),
      ),
    );
  }

  Widget _buildAnswerArea(BuildContext context, LetsCountLoaded state) {
    // If flamingo is showing on first load, wait for it to complete before showing answers
    if (showFlamingo && !flamingoAnimationComplete) {
      return const SizedBox.shrink();
    }
    // Wait for question animation to complete before showing answers
    if (!_questionAnimationComplete) {
      return const SizedBox.shrink();
    }
    return AnswerList(
      question: state.currentQuestion,
      answerStatus: state.answerStatus,
      selectedOption: state.selectedOption,
      shouldAutoPlay: widget.isVisible && _questionAnimationComplete,
      onAnswerSelected: (int index) {
        _bloc.add(SelectAnswer(index));
      },
    );
  }

  @override
  void handleFlamingoAnimationComplete() {
    super.handleFlamingoAnimationComplete();
    // Delay showing question image after flamingo animation completes
    if (mounted) {
      setState(() {
        _canShowQuestion = false;
      });
      Future.delayed(const Duration(seconds: 1), () {
        if (mounted) {
          setState(() {
            _canShowQuestion = true;
          });
        }
      });
    }
  }

  @override
  void didUpdateWidget(_LetsCountView oldWidget) {
    super.didUpdateWidget(oldWidget);
    handleVisibilityChange(oldWidget.isVisible, widget.isVisible);
    if (oldWidget.isVisible && !widget.isVisible) {
      _bloc.add(StopAudio());
      SoundService.stopAll();
    }
  }

  @override
  void dispose() {
    // The provider above may already have closed the bloc when the whole
    // screen goes away; adding to a closed bloc throws.
    if (!_bloc.isClosed) {
      _bloc.add(StopAudio());
    }
    SoundService.stopAll();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    scaler = ScreenScaler(context);
    final isMixMode = widget.gameData != null;
    final child = FlamingoOverlay(
      soundAssetPath: 'sounds/lets-count.mp3',
      show: showFlamingo,
      onAnimationComplete: handleFlamingoAnimationComplete,
      child: CongratsOverlay(
        show: _showCongratsOverlay,
        pronunciationAudioUrl: _pronunciationAudioUrl,
        onAnimationComplete: () {
          if (mounted) setState(() => _showCongratsOverlay = false);
          _bloc.add(CongratsOverlayComplete());
        },
        child: BlocListener<LetsCountBloc, LetsCountState>(
          listener: (context, state) {
            if (state is LetsCountCompleted) {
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
            if (state is LetsCountLoaded) {
              if (state.answerStatus == AnswerStatus.correct) {
                setState(() {
                  _pronunciationAudioUrl = state.selectedOption?.audioUrl;
                  _showCongratsOverlay = true;
                });
              }
              // Reset question animation complete when question changes or when starting a new question
              if (state.answerStatus == AnswerStatus.playing) {
                // Use a unique key to track question changes
                final questionKey =
                    '${state.currentQuestionIndex}_${state.currentQuestion.itemCount}';
                if (_lastQuestionKey != questionKey) {
                  _lastQuestionKey = questionKey;
                  setState(() {
                    _questionAnimationComplete = false;
                    _canShowQuestion =
                        true; // Reset to allow showing question for new questions
                  });
                }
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
            }
          },
          child: BlocBuilder<LetsCountBloc, LetsCountState>(
            builder: (context, state) {
              if (state is LetsCountLoading) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }

              if (state is LetsCountError) {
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
                                  _bloc.add(
                                    StopAudio(),
                                  );
                                  Navigator.of(context).pushNamedAndRemoveUntil(
                                    '/home',
                                    (route) => false,
                                  );
                                },
                              ),
                            ),
                            title: Text(
                              widget.title ?? "Let's Count",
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
                                  () => _bloc.add(
                                    LoadLetsCount(),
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

              if (state is! LetsCountLoaded) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }

              // Wait for flamingo decision before rendering to avoid flash
              if (isMixMode &&
                  !hasShownFlamingo &&
                  state.currentQuestionIndex == 0) {
                // Trigger flamingo check in next frame, return loading for now
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted && !hasShownFlamingo) {
                    checkAndShowFlamingoOnLoad(shouldShow: true);
                  }
                });
                return const Scaffold(body: Center(child: SizedBox.shrink()));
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
                            widget.title ?? "Let's Count",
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
                body: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 600),
                  switchInCurve: Curves.easeInOutCubic,
                  switchOutCurve: Curves.easeInOutCubic,
                  transitionBuilder: (
                    Widget child,
                    Animation<double> animation,
                  ) {
                    return ScaleTransition(
                      scale: animation,
                      alignment: Alignment.center,
                      child: FadeTransition(opacity: animation, child: child),
                    );
                  },
                  child:
                      showFlamingo && !flamingoAnimationComplete
                          ? _buildFullScreenQuestion(context, state)
                          : Column(
                            key: const ValueKey('normal_layout'),
                            children: [
                              // Padding(
                              //   padding: EdgeInsets.symmetric(
                              //     horizontal: scaler.w(20),
                              //     vertical: scaler.h(12),
                              //   ),
                              //   child: _buildHintText(),
                              // ),
                              // SizedBox(height: scaler.h(50)),
                              Expanded(
                                flex: 2,
                                child: _buildQuestionImage(context, state),
                              ),
                              Expanded(
                                flex: 1,
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: scaler.w(20),
                                    vertical: scaler.h(20),
                                  ),
                                  child: _buildAnswerArea(context, state),
                                ),
                              ),
                              if (state.isLoadingMore)
                                Padding(
                                  padding: EdgeInsets.only(
                                    bottom: scaler.h(12),
                                  ),
                                  child: const SizedBox(
                                    height: 28,
                                    width: 28,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                    ),
                                  ),
                                )
                              else
                                SizedBox(height: scaler.h(24)),
                            ],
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
