import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/features/look_and_say/bloc/look_and_say_bloc.dart';
import 'package:mingo_games/features/look_and_say/bloc/look_and_say_event.dart';
import 'package:mingo_games/features/look_and_say/bloc/look_and_say_state.dart';
import 'package:mingo_games/features/mix_mode/models/mix_mode_score_result.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mingo_games/web/net_image.dart';

import 'package:mingo_games/core/constants/game_sound_constants.dart';
import 'package:mingo_games/utils/sound_service.dart';

import 'package:mingo_games/utils/speech_feedback_helper.dart';
import 'package:mingo_games/widgets/custom_loading_indicator.dart';
import 'package:mingo_games/widgets/speech_score_screen.dart';
import 'package:mingo_games/widgets/voice_visualizer.dart';

class SayTheWordGameDialog extends StatefulWidget {
  const SayTheWordGameDialog({
    super.key,
    required this.gameData,
    this.isLastItem = false,
  });

  final Map<String, dynamic> gameData;
  final bool isLastItem;

  @override
  State<SayTheWordGameDialog> createState() => _SayTheWordGameDialogState();
}

class _SayTheWordGameDialogState extends State<SayTheWordGameDialog> {
  late ScreenScaler scaler;
  bool _isMicPressed = false;
  bool _hasPlayedInitialAudio = false;
  bool _isHandlingCorrect = false;

  Future<void> _handleCorrectAnswer(
    BuildContext context,
    LookAndSayLoaded state,
    NavigatorState nav,
    NavigatorState dialogNav,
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
              isLastItem: widget.isLastItem,
              congratsSoundAssetPath: 'assets/sounds/yahoo_flamingo_sound.mp3',
              onContinue: () {
                if (mounted) {
                  dialogNav.pop(
                    MixModeScoreResult.fromState(
                      target: state.currentItem.sentence,
                      state: state,
                      type: 'speech_box',
                    ),
                  );
                }
              },
            ),
      ),
    );
  }

  @override
  void dispose() {
    SoundService.stopPrompt();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    scaler = ScreenScaler(context);

    // Filter gameData to only include what's needed for a single item
    // The Bloc expects a map that might represent a full game load,
    // but here we want to force it to load a specific item if possible
    // or just pass the data as is and let the bloc handle it.
    // However, since we want a popup for a specific word, we might need to
    // ensure the bloc loads THAT specific word.
    // For now, passing the data as is.

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.zero,
      child: BlocProvider(
        create:
            (context) => LookAndSayBloc(
              gameData: widget.gameData,
              useSpeechEvaluation: true,
            )..add(LoadLookAndSay(gameData: widget.gameData)),
        child: BlocConsumer<LookAndSayBloc, LookAndSayState>(
          listener: (context, state) {
            if (state is LookAndSayLoaded) {
              // Auto-play audio on load
              if (!_hasPlayedInitialAudio && state.currentItem.audio != null) {
                _hasPlayedInitialAudio = true;
                // Tiny delay to ensure UI is ready or simply consistent with other games
                Future.delayed(const Duration(milliseconds: 300), () {
                  if (mounted) {
                    SoundService.playPromptUrlAndWait(
                      state.currentItem.audio!,
                      timeout: const Duration(seconds: 5),
                    );
                  }
                });
              }

              if (state.answerStatus == AnswerStatus.correct) {
                final nav = Navigator.of(context, rootNavigator: true);
                final dialogNav = Navigator.of(context);
                final hostRoute = ModalRoute.of(context);
                _handleCorrectAnswer(context, state, nav, dialogNav, hostRoute);
              } else if (state.answerStatus == AnswerStatus.incorrect) {
                SoundService.play('sounds/wrong-answer.mp3');
                final dialogBloc = context.read<LookAndSayBloc>();
                Future.delayed(const Duration(seconds: 2), () {
                  if (mounted) {
                    dialogBloc.add(RetryQuestion());
                  }
                });
              }
            }
          },
          builder: (context, state) {
            // If loading or error, handle appropriately.
            // For simplicity, we show content once loaded.
            if (state is LookAndSayLoading) {
              return const Center(child: CircularProgressIndicator());
            }
            if (state is LookAndSayError) {
              return Center(
                child: Text(
                  state.message,
                  style: const TextStyle(
                    color: Colors.white,
                  ),
                ),
              );
            }

            if (state is LookAndSayLoaded) {
              return Stack(
                children: [
                  // The dialog content
                  Align(
                    alignment: const Alignment(0, 0.3),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: scaler.w(16)),
                      child: Container(
                        width: scaler.w(
                          380,
                        ), // Slightly smaller than full screen width
                        height: scaler.h(720),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE6F5FF),
                          borderRadius: BorderRadius.circular(scaler.r(24)),
                        ),
                        child: Column(
                          children: [
                            Expanded(
                              child: Stack(
                                children: [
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
                                              scaler,
                                              state.currentItem.sample,
                                            ),
                                          ),
                                        ),
                                        const Spacer(flex: 4),
                                        SizedBox(
                                          height: scaler.h(100),
                                          child: Center(
                                            child:
                                                (state.answerStatus ==
                                                        AnswerStatus.correct)
                                                    ? const SizedBox.shrink()
                                                    : _buildMicrophoneButton(
                                                      context,
                                                      scaler,
                                                      state,
                                                    ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Positioned.fill(
                                    child: IgnorePointer(
                                      child: AnimatedOpacity(
                                        opacity:
                                            0.0, // Always visible/undimmed for popup
                                        duration: const Duration(
                                          milliseconds: 300,
                                        ),
                                        child: Container(
                                          color: Colors.black.withOpacity(0.5),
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
                                          const Spacer(flex: 5),
                                          Flexible(
                                            flex: 4,
                                            child: AnimatedScale(
                                              scale:
                                                  1.0, // Always revealed for popup
                                              duration: const Duration(
                                                milliseconds: 500,
                                              ),
                                              curve: Curves.elasticOut,
                                              child: _buildCloudBubble(
                                                context,
                                                scaler,
                                                state,
                                              ),
                                            ),
                                          ),
                                          const Spacer(flex: 4),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }
            return const SizedBox.shrink();
          },
        ),
      ),
    );
  }

  Widget _buildGameImage(ScreenScaler scaler, String? imagePath) {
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

  Widget _buildCloudBubble(
    BuildContext context,
    ScreenScaler scaler,
    LookAndSayLoaded state,
  ) {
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

  Widget _buildMicrophoneButton(
    BuildContext context,
    ScreenScaler scaler,
    LookAndSayLoaded state,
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
              context.read<LookAndSayBloc>().add(RetryQuestion());
            } else if (state.microphoneState == MicrophoneState.idle &&
                state.answerStatus == AnswerStatus.none) {
              context.read<LookAndSayBloc>().add(StartListening());
            } else if (state.microphoneState == MicrophoneState.listening) {
              context.read<LookAndSayBloc>().add(StopListening());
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
            fontSize: scaler.f(14),
            color: const Color(0xFF2E2E2E),
          ),
        ),
      ],
    );
  }
}
