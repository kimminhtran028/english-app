import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mingo_games/web/net_image.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/features/say_the_sentence/bloc/say_the_sentence_bloc.dart';
import 'package:mingo_games/features/say_the_sentence/bloc/say_the_sentence_event.dart';
import 'package:mingo_games/features/say_the_sentence/bloc/say_the_sentence_state.dart';
import 'package:mingo_games/features/mix_mode/models/mix_mode_score_result.dart';
import 'package:mingo_games/utils/sound_service.dart';
import 'package:mingo_games/utils/speech_feedback_helper.dart';
import 'package:mingo_games/widgets/flamingo_overlay.dart';
import 'package:mingo_games/widgets/mixins/flamingo_mix_mode_mixin.dart';
import 'package:mingo_games/widgets/custom_close_button.dart';
import 'package:mingo_games/widgets/speech_score_screen.dart';
import 'package:mingo_games/widgets/custom_loading_indicator.dart';
import 'package:mingo_games/core/constants/game_sound_constants.dart';

class SayTheSentenceScreen extends StatefulWidget {
  const SayTheSentenceScreen({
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
  State<SayTheSentenceScreen> createState() => _SayTheSentenceScreenState();
}

class _SayTheSentenceScreenState extends State<SayTheSentenceScreen>
    with FlamingoMixModeMixin<SayTheSentenceScreen> {
  late ScreenScaler scaler;
  bool _isMicPressed = false;
  bool _isDimmed = false;
  bool _cloudRevealed = true;
  String? _currentAudioUrl;
  int _lastPlayedIndex = -1;
  bool _isHandlingCorrect = false;

  Future<void> _handleCorrectAnswer(
    BuildContext context,
    SayTheSentenceLoaded state,
    SayTheSentenceBloc bloc,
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

    // 4. Play random compliment sound
    final compliments = GameSoundConstants.speechCompliments;
    final randomIndex = Random().nextInt(compliments.length);
    await SoundService.playAndWait(compliments[randomIndex]);

    if (!mounted || !hostRoute.isActive) return;

    // 5. Open SpeechScoreScreen with yahoo_flamingo_sound.mp3
    final sentence = state.currentItem.sentence;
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
  void didUpdateWidget(SayTheSentenceScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    handleVisibilityChange(oldWidget.isVisible, widget.isVisible);
  }

  @override
  bool get isVisible => widget.isVisible;

  @override
  bool get isMixMode => widget.gameData != null;

  Future<void> _playInitialAudioAndRevealMic(String audioUrl) async {
    if (!mounted || audioUrl.isEmpty) return;
    setState(() => _isDimmed = true);
    await SoundService.playUrlAndWait(
      audioUrl,
      timeout: const Duration(seconds: 15),
    );
    if (!mounted) return;
    setState(() => _isDimmed = false);
  }

  void _onFlamingoComplete() {
    handleFlamingoAnimationComplete();
    Future.delayed(const Duration(milliseconds: 500), () async {
      if (!mounted) return;
      setState(() {
        _isDimmed = true;
        _cloudRevealed = true;
      });
      final audioUrl = _currentAudioUrl;
      if (audioUrl != null && audioUrl.isNotEmpty) {
        await SoundService.playUrlAndWait(
          audioUrl,
          timeout: const Duration(seconds: 15),
        );
      }
      if (!mounted) return;
      setState(() => _isDimmed = false);
    });
  }

  @override
  void dispose() {
    // In mix mode, the parent (MixModeScreen) disposes child game widgets when
    // advancing between segments. Calling SoundService.stop() here races with
    // the next segment's playUrl() on the shared _player — known audioplayers
    // 6.x issue (see SoundService.playAndWait comment). Let MixModeScreen own
    // the stop when leaving mix mode.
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
    Widget image;
    if (imagePath == null || imagePath.isEmpty) {
      image = Image.asset('assets/images/bike.png', fit: BoxFit.cover);
    } else if (imagePath.startsWith('http://') ||
        imagePath.startsWith('https://')) {
      image = CachedNetworkImage(
        width: 400,
        imageUrl: imagePath,
        fit: BoxFit.cover,
        placeholder:
            (context, url) => const Center(child: CircularProgressIndicator()),
        errorWidget:
            (context, url, error) =>
                Image.asset('assets/images/bike.png', fit: BoxFit.cover),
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

  Widget _buildCloudBubble(BuildContext context, SayTheSentenceLoaded state) {
    const idleColor = Color(0xFF0098FA);
    const incorrectColor = Color(0xFFE05348);

    List<TextSpan> spans;
    final sentenceWords = state.currentItem.sentence.split(RegExp(r'\s+'));

    if (state.answerStatus != AnswerStatus.none &&
        state.evaluationResult != null &&
        state.evaluationResult!.isNotEmpty) {
      // Have evaluation results from API - use them for coloring
      spans = SpeechFeedbackHelper.buildSpeechFeedbackSpans(
        sentence: state.currentItem.sentence,
        userAnswer: state.currentItem.sentence,
        status: SpeechFeedbackStatus.correct,
        evaluationResult: state.evaluationResult,
      );
    } else if (state.answerStatus == AnswerStatus.incorrect) {
      // Error case (no evaluation results) - show all words in red
      spans = [];
      for (int i = 0; i < sentenceWords.length; i++) {
        if (i > 0) spans.add(const TextSpan(text: ' '));
        spans.add(
          TextSpan(
            text: sentenceWords[i],
            style: const TextStyle(color: incorrectColor),
          ),
        );
      }
    } else {
      // Default idle state - show sentence in blue
      spans = [];
      for (int i = 0; i < sentenceWords.length; i++) {
        if (i > 0) spans.add(const TextSpan(text: ' '));
        spans.add(
          TextSpan(
            text: sentenceWords[i],
            style: const TextStyle(color: idleColor),
          ),
        );
      }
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
          child: RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              style: TextStyle(
                fontSize: scaler.f(spans.length >= 4 ? 30 : 40),
                fontWeight: FontWeight.w600,
                fontFamily: 'Outfit',
              ),
              children: spans,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMicrophoneButton(
    SayTheSentenceLoaded state,
    SayTheSentenceBloc bloc,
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

    return BlocProvider(
      create:
          (context) =>
              SayTheSentenceBloc(gameData: widget.gameData)
                ..add(LoadSayTheSentence(gameData: widget.gameData)),
      child: FlamingoOverlay(
        soundAssetPath: 'assets/sounds/say-the-sentence.mp3',
        show: showFlamingo,
        onAnimationComplete: _onFlamingoComplete,
        child: Scaffold(
          backgroundColor: Colors.white,
          appBar:
              widget.hideAppBar
                  ? null
                  : AppBar(
                    centerTitle: true,
                    title: Text(
                      widget.title ?? 'Say the Sentence',
                      style: TextStyle(
                        color: const Color(0xFF2EABFB),
                        fontWeight: FontWeight.w600,
                        fontSize: scaler.f(20),
                      ),
                    ),
                    backgroundColor: Colors.white,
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
          body: SafeArea(
            child: BlocConsumer<SayTheSentenceBloc, SayTheSentenceState>(
              listener: (context, state) {
                if (state is SayTheSentenceCompleted) {
                  SoundService.stop();
                  Navigator.of(
                    context,
                    rootNavigator: true,
                  ).pushNamedAndRemoveUntil('/home', (route) => false);
                  return;
                }
                if (state is SayTheSentenceLoaded) {
                  _currentAudioUrl = state.currentItem.audio;
                  if (state.answerStatus == AnswerStatus.none) {
                    _isHandlingCorrect = false;
                  }
                  final shouldShowFlamingo =
                      isMixMode
                          ? !hasShownFlamingo
                          : (!hasShownFlamingo &&
                              state.currentItemIndex == 0 &&
                              state.answerStatus == AnswerStatus.none);

                  if (shouldShowFlamingo && isVisible && !hasShownFlamingo) {
                    _cloudRevealed = false;
                  }
                  checkAndShowFlamingoOnLoad(shouldShow: shouldShowFlamingo);

                  if (shouldShowFlamingo) {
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
                      Future.delayed(const Duration(milliseconds: 300), () {
                        if (mounted) _playInitialAudioAndRevealMic(audioUrl);
                      });
                    }
                  }

                  if (state.answerStatus == AnswerStatus.correct) {
                    final bloc = context.read<SayTheSentenceBloc>();
                    final nav = Navigator.of(context, rootNavigator: true);
                    final hostRoute = ModalRoute.of(context);
                    _handleCorrectAnswer(context, state, bloc, nav, hostRoute);
                  }
                }
              },
              builder: (context, state) {
                if (state is SayTheSentenceLoading) {
                  return _buildLoadingState();
                }

                if (state is SayTheSentenceError) {
                  return _buildErrorState(state.message);
                }

                if (state is SayTheSentenceLoaded) {
                  if (isVisible && !showFlamingo) {
                    // Check if we need to auto-start audio (e.g. became visible after load)
                    if (_lastPlayedIndex != state.currentItemIndex &&
                        state.answerStatus == AnswerStatus.none) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted && isVisible && !showFlamingo) {
                          _lastPlayedIndex = state.currentItemIndex;
                          final audio = state.currentItem.audio;
                          if (audio != null && audio.isNotEmpty) {
                            _playInitialAudioAndRevealMic(audio);
                          }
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

                  final bloc = context.read<SayTheSentenceBloc>();
                  final currentItem = state.currentItem;
                  final isCorrect = state.answerStatus == AnswerStatus.correct;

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
                              borderRadius: BorderRadius.circular(scaler.r(24)),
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
                              borderRadius: BorderRadius.circular(scaler.r(24)),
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
                                        height: scaler.h(140),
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
                                      scaler.h(36),
                                      scaler.w(20),
                                      scaler.h(8),
                                    ),
                                    child: Column(
                                      children: [
                                        Flexible(
                                          flex: 3,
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
  }
}
