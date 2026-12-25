import 'dart:async';
import 'dart:math';

import 'package:mingo_games/core/constants/game_sound_constants.dart';
import 'package:mingo_games/features/find_and_circle/bloc/find_and_circle_bloc.dart';
import 'package:mingo_games/features/find_and_circle/bloc/find_and_circle_event.dart';
import 'package:mingo_games/features/find_and_circle/bloc/find_and_circle_state.dart';
import 'package:mingo_games/features/find_and_circle/model/find_and_circle_model.dart';
import 'package:mingo_games/features/find_and_circle/view/widgets/find_and_circle_grid.dart';
import 'package:mingo_games/features/mix_mode/models/mix_mode_score_result.dart';
import 'package:mingo_games/l10n/l10n_extension.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/utils/sound_service.dart';
import 'package:mingo_games/widgets/api_error_widget.dart';
import 'package:mingo_games/widgets/custom_close_button.dart';
import 'package:mingo_games/widgets/custom_loading_indicator.dart';
import 'package:mingo_games/widgets/flamingo_overlay.dart';
import 'package:mingo_games/widgets/mixins/flamingo_mix_mode_mixin.dart';
import 'package:mingo_games/widgets/speech_score_screen.dart';
import 'package:mingo_games/widgets/voice_visualizer.dart';
import 'package:mingo_games/web/net_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({
    required this.color,
    required this.strokeWidth,
    required this.borderRadius,
  });

  final Color color;
  final double strokeWidth;
  final BorderRadius borderRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint =
        Paint()
          ..color = color
          ..strokeWidth = strokeWidth
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round;

    final Rect rect = Rect.fromLTWH(
      strokeWidth / 2,
      strokeWidth / 2,
      size.width - strokeWidth,
      size.height - strokeWidth,
    );
    final Path path =
        Path()..addRRect(borderRadius.resolve(TextDirection.ltr).toRRect(rect));

    const double dashLength = 8;
    const double gapLength = 5;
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
  bool shouldRepaint(_DashedBorderPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.borderRadius != borderRadius;
  }
}

class FindAndCircleScreen extends StatefulWidget {
  const FindAndCircleScreen({
    super.key,
    this.gameData,
    this.onComplete,
    this.onScoreResult,
    this.hideAppBar = false,
    this.isVisible = true,
    this.title,
  });

  final Map<String, dynamic>? gameData;
  final VoidCallback? onComplete;
  final ValueChanged<MixModeScoreResult>? onScoreResult;
  final bool hideAppBar;
  final bool isVisible;
  final String? title;

  @override
  State<FindAndCircleScreen> createState() => _FindAndCircleScreenState();
}

class _FindAndCircleScreenState extends State<FindAndCircleScreen>
    with FlamingoMixModeMixin<FindAndCircleScreen> {
  Timer? _wrongResetTimer;
  int _lastScoredIndex = -1;
  bool _isMicPressed = false;
  int? _lastAutoPlayedIndex;

  @override
  bool get isVisible => widget.isVisible;

  @override
  bool get isMixMode => widget.gameData != null;

  @override
  void didUpdateWidget(covariant FindAndCircleScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    handleVisibilityChange(oldWidget.isVisible, widget.isVisible);
    if (oldWidget.isVisible && !widget.isVisible) {
      SoundService.stop();
      SoundService.stopPrompt();
    }
  }

  @override
  void dispose() {
    _wrongResetTimer?.cancel();
    SoundService.stop();
    SoundService.stopPrompt();
    super.dispose();
  }

  void _onFlamingoComplete(BuildContext blocContext) {
    handleFlamingoAnimationComplete();
    _playCurrentAudioIfReady(blocContext, force: true);
  }

  void _playCurrentAudioIfReady(
    BuildContext blocContext, {
    bool force = false,
  }) {
    final FindAndCircleState state =
        blocContext.read<FindAndCircleBloc>().state;
    if (state is! FindAndCircleLoaded) return;
    if (!force && _lastAutoPlayedIndex == state.currentItemIndex) return;
    _lastAutoPlayedIndex = state.currentItemIndex;
    unawaited(_playWordAudio(state.currentItem.audio));
  }

  Future<void> _playWordAudio(String? audioUrl) async {
    if (!widget.isVisible || audioUrl == null || audioUrl.isEmpty) return;
    await SoundService.stop();
    await SoundService.stopPrompt();
    if (!mounted || !widget.isVisible) return;
    await SoundService.playPromptUrlAndWait(
      audioUrl,
      timeout: const Duration(seconds: 5),
    );
  }

  Future<void> _playSpeechPraise() async {
    if (!mounted || !widget.isVisible) return;
    await SoundService.playAndWait('assets/sounds/winner-game-sound.mp3');
    if (!mounted || !widget.isVisible) return;
    await Future<void>.delayed(const Duration(seconds: 1));
    if (!mounted || !widget.isVisible) return;

    final List<String> compliments = GameSoundConstants.speechCompliments;
    final int randomIndex = Random().nextInt(compliments.length);
    await SoundService.playAndWait(compliments[randomIndex]);
  }

  Future<void> _showScoreScreen(
    BuildContext context,
    FindAndCircleLoaded state,
  ) async {
    if (_lastScoredIndex == state.currentItemIndex) return;
    _lastScoredIndex = state.currentItemIndex;

    final FindAndCircleBloc bloc = context.read<FindAndCircleBloc>();
    final NavigatorState navigator = Navigator.of(context, rootNavigator: true);

    await SoundService.stop();
    await SoundService.stopPrompt();
    if (!mounted || !widget.isVisible) return;
    await _playSpeechPraise();
    if (!mounted || !widget.isVisible) return;

    navigator.push(
      MaterialPageRoute<void>(
        builder:
            (_) => SpeechScoreScreen.fromState(
              sentence: state.currentItem.word,
              state: state,
              isLastItem: state.isLastItem,
              congratsSoundAssetPath: 'assets/sounds/yahoo_flamingo_sound.mp3',
              onContinue: () {
                widget.onScoreResult?.call(
                  MixModeScoreResult.fromState(
                    target: state.currentItem.word,
                    state: state,
                    type: 'find-and-circle-speech',
                  ),
                );
                if (widget.onComplete != null) {
                  widget.onComplete!();
                } else {
                  bloc.add(const NextFindAndCircleItem());
                }
              },
            ),
      ),
    );
  }

  Widget _buildImageCard(FindAndCircleItem item, ScreenScaler scaler) {
    final String? image = item.image;
    Widget imageWidget;
    if (image == null || image.isEmpty) {
      imageWidget = Image.asset(
        'assets/images/word-scramble/school.png',
        fit: BoxFit.contain,
      );
    } else if (image.startsWith('http://') || image.startsWith('https://')) {
      imageWidget = CachedNetworkImage(
        imageUrl: image,
        fit: BoxFit.contain,
        placeholder:
            (BuildContext context, String url) =>
                const Center(child: CircularProgressIndicator()),
        errorWidget:
            (BuildContext context, String url, Object error) => Image.asset(
              'assets/images/word-scramble/school.png',
              fit: BoxFit.contain,
            ),
      );
    } else {
      imageWidget = Image.asset(image, fit: BoxFit.contain);
    }

    final BorderRadius borderRadius = BorderRadius.circular(scaler.r(20));
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: borderRadius,
        border: Border.all(color: const Color(0xFFE4F6FF), width: scaler.w(1)),
      ),
      child: Padding(
        padding: EdgeInsets.all(scaler.w(10)),
        child: CustomPaint(
          foregroundPainter: _DashedBorderPainter(
            color: const Color(0xFFB7E4FF),
            strokeWidth: scaler.w(1),
            borderRadius: BorderRadius.circular(scaler.r(14)),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: scaler.w(15),
              vertical: scaler.h(10),
            ),
            child: Column(
              children: <Widget>[
                SizedBox(
                  height: scaler.h(110),
                  child: Center(child: imageWidget),
                ),
                SizedBox(height: scaler.h(8)),
                Text(
                  item.text,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: const Color(0xFF159DFD),
                    fontSize: scaler.f(18),
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Outfit',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSpeakerButton(FindAndCircleLoaded state, ScreenScaler scaler) {
    return AnimatedOpacity(
      opacity: 1.0,
      duration: const Duration(milliseconds: 220),
      child: IgnorePointer(
        ignoring: false,
        child: GestureDetector(
          onTap: () => _playWordAudio(state.currentItem.audio),
          child: Container(
            width: scaler.s(40),
            height: scaler.s(40),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(
                color: const Color(0xFF65C7FF),
                width: scaler.w(2),
              ),
            ),
            child: Center(
              child: SvgPicture.asset(
                'assets/images/volume-custom.svg',
                width: scaler.s(24),
                height: scaler.s(24),
                colorFilter: const ColorFilter.mode(
                  Color(0xFF37B6FF),
                  BlendMode.srcIn,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMicControls(
    BuildContext context,
    FindAndCircleLoaded state,
    ScreenScaler scaler,
  ) {
    final FindAndCircleBloc bloc = context.read<FindAndCircleBloc>();
    final bool isProcessing =
        state.microphoneState == FindAndCircleMicrophoneState.processing;
    final bool isListening =
        state.microphoneState == FindAndCircleMicrophoneState.listening;

    return AnimatedOpacity(
      opacity:
          state.answerStatus == FindAndCircleAnswerStatus.correct ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 220),
      child: IgnorePointer(
        ignoring: state.answerStatus != FindAndCircleAnswerStatus.correct,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (isListening)
              VoiceVisualizer(
                scaler: scaler,
                dbStream: bloc.dbLevelStream,
                isListening: true,
              )
            else
              SizedBox(height: scaler.h(34)),
            SizedBox(height: scaler.h(4)),
            GestureDetector(
              onTapDown: (_) => setState(() => _isMicPressed = true),
              onTapCancel: () => setState(() => _isMicPressed = false),
              onTapUp: (_) => setState(() => _isMicPressed = false),
              onTap: () {
                if (isProcessing) return;
                if (isListening) {
                  bloc.add(const StopListening());
                } else {
                  bloc.add(const StartListening());
                }
              },
              child: AnimatedScale(
                scale: _isMicPressed ? 1.1 : 1,
                duration: const Duration(milliseconds: 140),
                child: Container(
                  width: scaler.w(70),
                  height: scaler.h(70),
                  decoration: BoxDecoration(
                    color: isListening ? const Color(0xFF2EABFB) : Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.16),
                        blurRadius: 9,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Center(
                    child:
                        isProcessing
                            ? CustomLoadingIndicator(
                              width: scaler.w(50),
                              height: scaler.h(50),
                            )
                            : SvgPicture.asset(
                              isListening
                                  ? 'assets/images/speech_icon.svg'
                                  : 'assets/images/mic_icon.svg',
                              width: scaler.w(30),
                              height: scaler.h(34),
                              colorFilter: ColorFilter.mode(
                                isListening
                                    ? Colors.white
                                    : const Color(0xFF1C274C),
                                BlendMode.srcIn,
                              ),
                            ),
                  ),
                ),
              ),
            ),
            SizedBox(height: scaler.h(6)),
            Text(
              isProcessing
                  ? 'Processing...'
                  : isListening
                  ? 'Tap to stop'
                  : 'Tap to speak',
              style: TextStyle(
                color: const Color(0xFF606B75),
                fontSize: scaler.f(11),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGameBody(
    BuildContext context,
    FindAndCircleLoaded state,
    ScreenScaler scaler,
  ) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  scaler.w(20),
                  scaler.h(8),
                  scaler.w(20),
                  scaler.h(12),
                ),
                child: Column(
                  children: <Widget>[
                    _buildImageCard(state.currentItem, scaler),
                    SizedBox(height: scaler.h(8)),
                    Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.topCenter,
                      children: <Widget>[
                        Padding(
                          padding: EdgeInsets.only(top: scaler.h(18)),
                          child: Center(
                            child: SizedBox(
                              width: scaler.w(290),
                              child: FindAndCircleGrid(
                                item: state.currentItem,
                                selectedCells: state.selectedCells,
                                answerStatus: state.answerStatus,
                                onSelectionChanged:
                                    (List<FindAndCircleCell> cells) => context
                                        .read<FindAndCircleBloc>()
                                        .add(UpdateSelectedCells(cells)),
                                onSelectionEnded:
                                    () => context.read<FindAndCircleBloc>().add(
                                      const SubmitSelectedCells(),
                                    ),
                              ),
                            ),
                          ),
                        ),
                        _buildSpeakerButton(state, scaler),
                      ],
                    ),
                    const Spacer(),
                    _buildMicControls(context, state, scaler),
                    SizedBox(height: scaler.h(12)),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildLoadedListener(BuildContext context, FindAndCircleState state) {
    final ScreenScaler scaler = ScreenScaler(context);

    if (state is FindAndCircleLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state is FindAndCircleError) {
      final bool isEmpty = state.message == 'No puzzles available';
      return ApiErrorWidget(
        message: isEmpty ? context.l10n.no_find_and_circle_items : null,
        onRetry:
            () => context.read<FindAndCircleBloc>().add(
              LoadFindAndCircle(gameData: widget.gameData),
            ),
      );
    }

    if (state is FindAndCircleLoaded) {
      return _buildGameBody(context, state, scaler);
    }

    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    final ScreenScaler scaler = ScreenScaler(context);

    return BlocProvider<FindAndCircleBloc>(
      create:
          (_) =>
              FindAndCircleBloc()
                ..add(LoadFindAndCircle(gameData: widget.gameData)),
      child: Builder(
        builder: (BuildContext context) {
          return FlamingoOverlay(
            soundAssetPath: 'assets/sounds/circle-the-letter.mp3',
            show: showFlamingo,
            onAnimationComplete: () => _onFlamingoComplete(context),
            child: Scaffold(
              backgroundColor: Colors.white,
              appBar:
                  widget.hideAppBar
                      ? null
                      : AppBar(
                        title: Text(
                          widget.title ?? 'Find and Circle',
                          style: TextStyle(
                            color: const Color(0xFF2EABFB),
                            fontWeight: FontWeight.w600,
                            fontSize: scaler.f(18),
                            fontFamily: 'Outfit',
                          ),
                        ),
                        centerTitle: true,
                        backgroundColor: Colors.white,
                        elevation: 0,
                        leading: Padding(
                          padding: EdgeInsets.only(left: scaler.w(14)),
                          child: CustomCloseButton(
                            onPressed: () {
                              SoundService.stop();
                              SoundService.stopPrompt();
                              if (widget.onComplete != null) {
                                widget.onComplete!();
                              } else {
                                Navigator.of(
                                  context,
                                  rootNavigator: true,
                                ).pushNamedAndRemoveUntil(
                                  '/home',
                                  (route) => false,
                                );
                              }
                            },
                          ),
                        ),
                      ),
              body: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: SvgPicture.asset(
                      'assets/images/word-scramble/bg_scramble_1.svg',
                      fit: BoxFit.cover,
                    ),
                  ),
                  SafeArea(
                    child: BlocConsumer<FindAndCircleBloc, FindAndCircleState>(
                      listener: (
                        BuildContext context,
                        FindAndCircleState state,
                      ) {
                        if (state is FindAndCircleLoaded) {
                          checkAndShowFlamingoOnLoad(
                            shouldShow:
                                state.currentItemIndex == 0 &&
                                !hasShownFlamingo,
                          );

                          if (!showFlamingo &&
                              state.answerStatus ==
                                  FindAndCircleAnswerStatus.selecting) {
                            _playCurrentAudioIfReady(context);
                          }

                          if (state.answerStatus ==
                              FindAndCircleAnswerStatus.wrong) {
                            SoundService.play('assets/sounds/wrong-answer.mp3');
                            _wrongResetTimer?.cancel();
                            final FindAndCircleBloc bloc =
                                context.read<FindAndCircleBloc>();
                            _wrongResetTimer = Timer(
                              const Duration(milliseconds: 700),
                              () {
                                if (mounted) {
                                  bloc.add(const ResetSelection());
                                }
                              },
                            );
                          }

                          if (state.answerStatus ==
                                  FindAndCircleAnswerStatus.correct &&
                              state.microphoneState ==
                                  FindAndCircleMicrophoneState.idle &&
                              state.userAnswer.isEmpty) {
                            unawaited(() async {
                              await SoundService.playAndWait('assets/sounds/correct.mp3');
                              if (mounted) {
                                await SoundService.play('assets/sounds/tap-to-say-the-word.mp3');
                              }
                            }());
                          }

                          if (state.userAnswer.isNotEmpty &&
                              state.overallScore != null) {
                            _showScoreScreen(context, state);
                          }
                        }

                        if (state is FindAndCircleCompleted) {
                          SoundService.stop();
                          SoundService.stopPrompt();
                          if (widget.onComplete != null) {
                            widget.onComplete!();
                          } else {
                            Navigator.of(
                              context,
                              rootNavigator: true,
                            ).pushNamedAndRemoveUntil(
                              '/home',
                              (route) => false,
                            );
                          }
                        }
                      },
                      builder: _buildLoadedListener,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
