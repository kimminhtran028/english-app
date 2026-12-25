import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mingo_games/web/net_image.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/features/look_and_say/bloc/look_and_say_bloc.dart';
import 'package:mingo_games/features/look_and_say/bloc/look_and_say_event.dart';
import 'package:mingo_games/features/look_and_say/bloc/look_and_say_state.dart';
import 'package:mingo_games/features/mix_mode/models/mix_mode_score_result.dart';
import 'package:mingo_games/core/constants/game_sound_constants.dart';
import 'package:mingo_games/utils/sound_service.dart';
import 'package:mingo_games/utils/speech_feedback_helper.dart';
import 'package:mingo_games/widgets/flamingo_overlay.dart';
import 'package:mingo_games/widgets/mixins/flamingo_mix_mode_mixin.dart';
import 'package:mingo_games/widgets/custom_close_button.dart';
import 'package:mingo_games/widgets/congrats_overlay.dart';
import 'package:mingo_games/widgets/custom_loading_indicator.dart';
import 'package:mingo_games/widgets/speech_score_screen.dart';
import 'package:mingo_games/widgets/voice_visualizer.dart';

class LookAndSayScreen extends StatefulWidget {
  const LookAndSayScreen({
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
  State<LookAndSayScreen> createState() => _LookAndSayScreenState();
}

class _LookAndSayScreenState extends State<LookAndSayScreen>
    with FlamingoMixModeMixin<LookAndSayScreen> {
  late ScreenScaler scaler;
  bool _isMicPressed = false;
  bool _showCongratsOverlay = false;
  bool _isDimmed = false;
  bool _cloudRevealed = true;
  bool _isHandlingCorrect = false;

  Future<void> _handleCorrectAnswer(
    BuildContext context,
    LookAndSayLoaded state,
    LookAndSayBloc bloc,
    NavigatorState nav,
    ModalRoute? hostRoute,
  ) async {
    if (_isHandlingCorrect) return;
    _isHandlingCorrect = true;

    // 1. Play pronunciation audio of correct answer first if available
    await SoundService.stop();
    await SoundService.stopPrompt();
    final audioUrl = state.currentItem.audio;
    if (audioUrl != null && audioUrl.isNotEmpty) {
      await SoundService.playPromptUrlAndWait(audioUrl);
    }

    if (!mounted || hostRoute == null || !hostRoute.isActive) return;

    // 2. Play standard correct game sound: winner-game-sound.mp3
    await SoundService.playAndWait('assets/sounds/winner-game-sound.mp3');

    if (!mounted || !hostRoute.isActive) return;

    // 3. Wait 1s
    await Future.delayed(const Duration(seconds: 1));

    if (!mounted || !hostRoute.isActive) return;

    // 4. Play random compliment sound from assets/sounds/compliment/
    final compliments = GameSoundConstants.speechCompliments;
    final randomIndex = Random().nextInt(compliments.length);
    await SoundService.playAndWait(compliments[randomIndex]);

    if (!mounted || !hostRoute.isActive) return;

    // 5. Open SpeechScoreScreen with yahoo_flamingo_sound.mp3
    nav.push(
      MaterialPageRoute(
        builder:
            (_) => SpeechScoreScreen.fromState(
              sentence: state.currentItem.sentence,
              state: state,
              isLastItem: state.currentItemIndex == state.items.length - 1,
              congratsSoundAssetPath: 'assets/sounds/yahoo_flamingo_sound.mp3',
              onContinue: () {
                widget.onScoreResult?.call(
                  MixModeScoreResult.fromState(
                    target: state.currentItem.sentence,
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
  void didUpdateWidget(LookAndSayScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    handleVisibilityChange(oldWidget.isVisible, widget.isVisible);
  }

  void _onFlamingoComplete(BuildContext context) {
    handleFlamingoAnimationComplete();
    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted) {
        setState(() {
          _cloudRevealed = true;
        });

        // Use the passed context which has access to the provider
        final state = context.read<LookAndSayBloc>().state;
        if (state is LookAndSayLoaded) {
          _lastPlayedIndex = state.currentItemIndex;
          _playAudio(state.currentItem.audio);
        }
      }
    });
  }

  // To track played standard audio to avoid double play if widget rebuilds or state updates without question change
  int _lastPlayedIndex = -1;

  Future<void> _playAudio(String? audioUrl) async {
    if (audioUrl != null && audioUrl.isNotEmpty) {
      await SoundService.playPromptUrlAndWait(
        audioUrl,
        timeout: const Duration(seconds: 5),
      );
    }
  }

  @override
  void dispose() {
    if (!isMixMode) {
      SoundService.stop();
      SoundService.stopPrompt();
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
                  fontFamily: 'Outfit',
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
    Widget image;
    if (imagePath == null || imagePath.isEmpty) {
      image = Image.asset(
        'assets/images/word-scramble/rabit.png',
        fit: BoxFit.cover,
      );
    } else if (imagePath.startsWith('http://') ||
        imagePath.startsWith('https://')) {
      image = CachedNetworkImage(
        width: 420,
        imageUrl: imagePath,
        fit: BoxFit.cover,
        placeholder:
            (context, url) => const Center(child: CircularProgressIndicator()),
        errorWidget:
            (context, url, error) => Image.asset(
              'assets/images/word-scramble/rabit.png',
              fit: BoxFit.cover,
            ),
      );
    } else {
      image = Image.asset(imagePath, fit: BoxFit.cover);
    }

    return AspectRatio(
      aspectRatio: 1,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(scaler.r(16)),
        child: image,
      ),
    );
  }

  Widget _buildCloudBubble(BuildContext context, LookAndSayLoaded state) {
    final spans = SpeechFeedbackHelper.buildSpeechFeedbackSpans(
      sentence: state.currentItem.sentence,
      userAnswer: state.userAnswer,
      status:
          state.answerStatus == AnswerStatus.correct
              ? SpeechFeedbackStatus.correct
              : SpeechFeedbackStatus.incorrect,
      evaluationResult: state.evaluationResult,
      keywordData:
          state.currentItem.keywordData
              .map((k) => KeywordColorData(text: k.text, color: k.color))
              .toList(),
    );

    final isListening = state.microphoneState == MicrophoneState.listening;
    final isProcessing = state.microphoneState == MicrophoneState.processing;

    final showText = state.userAnswer.isNotEmpty;
    final showVisualizer = state.userAnswer.isEmpty || isListening || isProcessing;

    Widget bubbleContent;

    if (showText && showVisualizer) {
      bubbleContent = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              style: TextStyle(
                fontSize: scaler.f(40),
                fontWeight: FontWeight.w600,
                fontFamily: 'Outfit',
              ),
              children: spans,
            ),
          ),
          SizedBox(height: scaler.h(12)),
          AnimatedOpacity(
            opacity: isProcessing ? 0.0 : 1.0,
            duration: const Duration(milliseconds: 250),
            child: VoiceVisualizer(
              scaler: scaler,
              dbStream: context.read<LookAndSayBloc>().dbLevelStream,
              isListening: isListening,
            ),
          ),
        ],
      );
    } else if (showVisualizer) {
      bubbleContent = AnimatedOpacity(
        opacity: isProcessing ? 0.0 : 1.0,
        duration: const Duration(milliseconds: 250),
        child: VoiceVisualizer(
          scaler: scaler,
          dbStream: context.read<LookAndSayBloc>().dbLevelStream,
          isListening: isListening,
        ),
      );
    } else {
      bubbleContent = RichText(
        textAlign: TextAlign.center,
        text: TextSpan(
          style: TextStyle(
            fontSize: scaler.f(40),
            fontWeight: FontWeight.w600,
            fontFamily: 'Outfit',
          ),
          children: spans,
        ),
      );
    }

    return Stack(
      alignment: Alignment.center,
      children: [
        SvgPicture.asset(
          'assets/images/cloud.svg',
          width: scaler.w(460),
          fit: BoxFit.contain,
        ),
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: scaler.w(44),
            vertical: scaler.h(18),
          ),
          child: bubbleContent,
        ),
      ],
    );
  }

  Widget _buildMicrophoneButton(LookAndSayLoaded state, LookAndSayBloc bloc) {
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
                    color: Colors.black.withOpacity(0.15),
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

    final isMixMode = widget.gameData != null;
    return BlocProvider(
      create:
          (context) => LookAndSayBloc(
            gameData: widget.gameData,
            useSpeechEvaluation: true,
          )..add(LoadLookAndSay(gameData: widget.gameData)),
      child: Builder(
        builder: (context) {
          return CongratsOverlay(
            show: _showCongratsOverlay,
            stopSoundOnDispose: !isMixMode,
            onAnimationComplete: () {
              setState(() {
                _showCongratsOverlay = false;
              });
            },
            child: FlamingoOverlay(
              soundAssetPath: 'assets/sounds/look-and-say.mp3',
              show: showFlamingo,
              onAnimationComplete: () => _onFlamingoComplete(context),
              child: Scaffold(
                backgroundColor: Colors.white,
                appBar:
                    widget.hideAppBar
                        ? null
                        : AppBar(
                          centerTitle: true,
                          title: Text(
                            widget.title ?? 'Look and Say',
                            style: TextStyle(
                              color: const Color(0xFF2EABFB),
                              fontWeight: FontWeight.w600,
                              fontSize: 20,
                            ),
                          ),
                          backgroundColor: Colors.white,
                          elevation: 0,
                          leading: Padding(
                            padding: EdgeInsets.only(left: scaler.w(16)),
                            child: CustomCloseButton(
                              onPressed: () {
                                SoundService.stop();
                                SoundService.stopPrompt();
                                Navigator.of(
                                  context,
                                  rootNavigator: true,
                                ).pushNamedAndRemoveUntil(
                                  '/home',
                                  (route) => false,
                                );
                              },
                            ),
                          ),
                        ),
                body: SafeArea(
                  child: BlocConsumer<LookAndSayBloc, LookAndSayState>(
                    listener: (context, state) {
                      if (state is LookAndSayCompleted) {
                        SoundService.stop();
                        SoundService.stopPrompt();
                        Navigator.of(
                          context,
                          rootNavigator: true,
                        ).pushNamedAndRemoveUntil('/home', (route) => false);
                        return;
                      }
                      if (state is LookAndSayLoaded) {
                        if (state.answerStatus == AnswerStatus.none) {
                          _isHandlingCorrect = false;
                        }

                        final shouldShowFlamingo =
                            isMixMode
                                ? !hasShownFlamingo
                                : (!hasShownFlamingo &&
                                    state.currentItemIndex == 0 &&
                                    state.answerStatus == AnswerStatus.none);

                        if (shouldShowFlamingo &&
                            isVisible &&
                            !hasShownFlamingo) {
                          _cloudRevealed = false;
                        }

                        checkAndShowFlamingoOnLoad(
                          shouldShow: shouldShowFlamingo,
                        );

                        if (shouldShowFlamingo && isVisible) {
                          _lastPlayedIndex = state.currentItemIndex;
                        }

                        // Logic to play audio for NEW questions when no flamingo is showing
                        if (!shouldShowFlamingo &&
                            _lastPlayedIndex != state.currentItemIndex &&
                            state.answerStatus == AnswerStatus.none &&
                            isVisible) {
                          _lastPlayedIndex = state.currentItemIndex;
                          final audioUrl = state.currentItem.audio;
                          if (audioUrl != null && audioUrl.isNotEmpty) {
                            // Small delay to ensure smooth transition
                            Future.delayed(
                              const Duration(milliseconds: 300),
                              () {
                                if (mounted && isVisible) {
                                  _playAudio(audioUrl);
                                }
                              },
                            );
                          }
                        }

                        if (state.answerStatus == AnswerStatus.correct) {
                          final bloc = context.read<LookAndSayBloc>();
                          final nav = Navigator.of(
                            context,
                            rootNavigator: true,
                          );
                          final hostRoute = ModalRoute.of(context);
                          _handleCorrectAnswer(context, state, bloc, nav, hostRoute);
                        } else if (state.answerStatus ==
                            AnswerStatus.incorrect) {
                          SoundService.play('sounds/wrong-answer.mp3');
                          Future.delayed(const Duration(seconds: 2), () {
                            if (mounted) {
                              context.read<LookAndSayBloc>().add(
                                RetryQuestion(),
                              );
                            }
                          });
                        }
                      }
                    },
                    builder: (context, state) {
                      if (state is LookAndSayLoaded &&
                          isVisible &&
                          !showFlamingo) {
                        // Check if we need to auto-start audio (e.g. became visible after load)
                        if (_lastPlayedIndex != state.currentItemIndex &&
                            state.answerStatus == AnswerStatus.none) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted && isVisible && !showFlamingo) {
                              _lastPlayedIndex = state.currentItemIndex;
                              _playAudio(state.currentItem.audio);
                            }
                          });
                        }
                        // Ensure cloud is revealed if it was hidden
                        if (!_cloudRevealed) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted && !_cloudRevealed) {
                              setState(() => _cloudRevealed = true);
                            }
                          });
                        }
                      }

                      if (state is LookAndSayLoading) {
                        return _buildLoadingState();
                      }

                      if (state is LookAndSayError) {
                        return _buildErrorState(state.message);
                      }

                      if (state is LookAndSayLoaded) {
                        final bloc = context.read<LookAndSayBloc>();
                        final currentItem = state.currentItem;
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
                                child: Container(
                                  width: double.infinity,
                                  margin: EdgeInsets.only(top: scaler.s(12)),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE6F5FF),
                                    borderRadius: BorderRadius.circular(
                                      scaler.r(24),
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.08),
                                        offset: const Offset(0, 4),
                                        blurRadius: 16,
                                        spreadRadius: 0,
                                      ),
                                    ],
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(
                                      scaler.r(24),
                                    ),
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        Positioned(
                                          left: 0,
                                          right: 0,
                                          bottom: 0,
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.only(
                                              bottomLeft: Radius.circular(
                                                scaler.r(24),
                                              ),
                                              bottomRight: Radius.circular(
                                                scaler.r(24),
                                              ),
                                            ),
                                            child: SizedBox(
                                              height: scaler.h(200),
                                              width: double.infinity,
                                              child: SvgPicture.asset(
                                                'assets/images/cloud-pattern.svg',
                                                width: double.infinity,
                                                fit: BoxFit.fill,
                                              ),
                                            ),
                                          ),
                                        ),
                                        Padding(
                                          padding: EdgeInsets.fromLTRB(
                                            scaler.w(20),
                                            scaler.h(12),
                                            scaler.w(20),
                                            scaler.h(8),
                                          ),
                                          child: Column(
                                            children: [
                                              Flexible(
                                                flex: 4,
                                                child: Container(
                                                  constraints: BoxConstraints(
                                                    maxHeight: scaler.h(240),
                                                    maxWidth: scaler.w(240),
                                                  ),
                                                  alignment: Alignment.center,
                                                  child: _buildGameImage(
                                                    currentItem.sample,
                                                  ),
                                                ),
                                              ),
                                              const Spacer(flex: 3),
                                              SizedBox(
                                                height: scaler.h(100),
                                                child: Center(
                                                  child:
                                                      (showFlamingo ||
                                                              !_cloudRevealed ||
                                                              _isDimmed ||
                                                              isCorrect)
                                                          ? const SizedBox.shrink()
                                                          : _buildMicrophoneButton(
                                                            state,
                                                            bloc,
                                                          ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Positioned.fill(
                                          child: IgnorePointer(
                                            child: AnimatedOpacity(
                                              opacity: _isDimmed ? 1.0 : 0.0,
                                              duration: const Duration(
                                                milliseconds: 300,
                                              ),
                                              child: Container(
                                                color: Colors.black.withValues(
                                                  alpha: 0.5,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        Padding(
                                          padding: EdgeInsets.fromLTRB(
                                            scaler.w(20),
                                            scaler.h(12),
                                            scaler.w(20),
                                            scaler.h(8),
                                          ),
                                          child: IgnorePointer(
                                            child: Column(
                                              children: [
                                                const Spacer(flex: 4),
                                                Flexible(
                                                  flex: 3,
                                                  child: AnimatedScale(
                                                    scale:
                                                        (!showFlamingo &&
                                                                _cloudRevealed)
                                                            ? 1.0
                                                            : 0.0,
                                                    duration: const Duration(
                                                      milliseconds: 500,
                                                    ),
                                                    curve: Curves.elasticOut,
                                                    child: _buildCloudBubble(
                                                      context,
                                                      state,
                                                    ),
                                                  ),
                                                ),
                                                SizedBox(height: scaler.h(200)),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      return const SizedBox.shrink();
                    },
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
