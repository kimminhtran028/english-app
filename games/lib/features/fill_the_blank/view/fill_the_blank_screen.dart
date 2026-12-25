import 'dart:math';

import 'package:mingo_games/web/net_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mingo_games/core/constants/app_icons.dart';

import 'package:mingo_games/core/constants/game_sound_constants.dart';
import 'package:mingo_games/features/mix_mode/models/mix_mode_score_result.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/utils/sound_service.dart';
import 'package:mingo_games/widgets/custom_close_button.dart';
import 'package:mingo_games/widgets/congrats_overlay.dart';
import 'package:mingo_games/widgets/custom_loading_indicator.dart';
import 'package:mingo_games/widgets/flamingo_overlay.dart';
import 'package:mingo_games/widgets/mixins/flamingo_mix_mode_mixin.dart';
import 'package:mingo_games/widgets/speech_score_screen.dart';
import 'package:mingo_games/widgets/voice_visualizer.dart';

import '../bloc/index.dart';
import '../model/fill_the_blank_model.dart';

/// Dashed rounded-rect border used for empty input blanks.
class _DashedRRectPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double borderRadius;
  final double dashWidth;
  final double dashSpace;

  _DashedRRectPainter({
    required this.color,
    this.strokeWidth = 2.0,
    required this.borderRadius,
    this.dashWidth = 4.0,
    this.dashSpace = 3.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final inset = strokeWidth / 2;
    final path =
        Path()..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              inset,
              inset,
              size.width - strokeWidth,
              size.height - strokeWidth,
            ),
            Radius.circular(
              (borderRadius - inset).clamp(0.0, double.infinity).toDouble(),
            ),
          ),
        );
    final metrics = path.computeMetrics();
    final paint =
        Paint()
          ..color = color
          ..strokeWidth = strokeWidth
          ..style = PaintingStyle.stroke;

    for (final metric in metrics) {
      double distance = 0;
      while (distance < metric.length) {
        final end = (distance + dashWidth).clamp(0.0, metric.length).toDouble();
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance = end + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}

class FillTheBlankScreen extends StatefulWidget {
  const FillTheBlankScreen({
    super.key,
    this.hideAppBar = false,
    this.isVisible = true,
    this.gameData,
    this.onComplete,
    this.onScoreResult,
    this.title,
  });

  final bool hideAppBar;
  final bool isVisible;
  final Map<String, dynamic>? gameData;
  final VoidCallback? onComplete;
  final ValueChanged<MixModeScoreResult>? onScoreResult;
  final String? title;

  @override
  State<FillTheBlankScreen> createState() => _FillTheBlankScreenState();
}

class _FillTheBlankScreenState extends State<FillTheBlankScreen> {
  @override
  void dispose() {
    SoundService.stopAll();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create:
          (context) =>
              FillTheBlankBloc(gameData: widget.gameData)
                ..add(LoadFillTheBlank(gameData: widget.gameData)),
      child: _FillTheBlankView(
        hideAppBar: widget.hideAppBar,
        isVisible: widget.isVisible,
        onComplete: widget.onComplete,
        onScoreResult: widget.onScoreResult,
        isMixMode: widget.gameData != null,
        title: widget.title,
      ),
    );
  }
}

class _FillTheBlankView extends StatefulWidget {
  const _FillTheBlankView({
    required this.hideAppBar,
    required this.isVisible,
    this.onComplete,
    this.onScoreResult,
    this.isMixMode = false,
    this.title,
  });

  final bool hideAppBar;
  final bool isVisible;
  final VoidCallback? onComplete;
  final ValueChanged<MixModeScoreResult>? onScoreResult;
  final bool isMixMode;
  final String? title;

  @override
  State<_FillTheBlankView> createState() => _FillTheBlankViewState();
}

class _FillTheBlankViewState extends State<_FillTheBlankView>
    with FlamingoMixModeMixin<_FillTheBlankView> {
  late ScreenScaler scaler;

  static const String _introSoundPath = 'assets/sounds/fill-the-blank.mp3';

  bool _showCongratsOverlay = false;
  bool _shouldMoveToNextAfterCongrats = false;
  String? _pronunciationAudioUrl;
  int _lastSpokenIndex = -1;
  bool _isShowingScore = false;

  @override
  bool get isVisible => widget.isVisible;

  @override
  bool get isMixMode => widget.isMixMode;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = context.read<FillTheBlankBloc>().state;
      if (state is FillTheBlankLoaded) {
        _maybeShowIntro(state);
      }
    });
  }

  @override
  void didUpdateWidget(_FillTheBlankView oldWidget) {
    super.didUpdateWidget(oldWidget);
    handleVisibilityChange(oldWidget.isVisible, widget.isVisible);
    if (oldWidget.isVisible && !widget.isVisible) {
      SoundService.stopAll();
    } else if (!oldWidget.isVisible && widget.isVisible) {
      final state = context.read<FillTheBlankBloc>().state;
      if (state is FillTheBlankLoaded && hasShownFlamingo && !showFlamingo) {
        _speakCurrent(state, force: true);
      }
    }
  }

  /// Shows the flamingo intro (once) for the first question when visible.
  void _maybeShowIntro(FillTheBlankLoaded state) {
    markDataLoaded();
    if (!widget.isVisible) return;
    final shouldShow =
        widget.isMixMode
            ? !hasShownFlamingo
            : (!hasShownFlamingo &&
                state.currentItemIndex == 0 &&
                state.answerStatus == AnswerStatus.playing);
    checkAndShowFlamingoOnLoad(shouldShow: shouldShow);
  }

  /// Praise the child, then push the shared score screen for the reading they
  /// just gave. The score screen runs its own congrats animation and pops
  /// itself, then `onContinue` reports the score and moves the game on.
  Future<void> _openScoreScreen(
    BuildContext context,
    FillTheBlankLoaded state,
  ) async {
    if (_isShowingScore) return;
    _isShowingScore = true;

    final bloc = context.read<FillTheBlankBloc>();
    final nav = Navigator.of(context, rootNavigator: true);
    final hostRoute = ModalRoute.of(context);
    final isMixModeLocal = widget.isMixMode;
    // Same string the reading was scored against, so the score screen's
    // per-word highlighting lines up with the API's results.
    final word = state.currentItem.speechRefText;

    final compliments = GameSoundConstants.speechCompliments;
    await SoundService.playAndWait(
      compliments[Random().nextInt(compliments.length)],
    );

    // In mix mode this segment can be swapped out while the compliment is still
    // playing — pushing then would drop the score screen on top of whatever
    // game came next.
    if (!mounted ||
        !widget.isVisible ||
        hostRoute == null ||
        !hostRoute.isActive) {
      _isShowingScore = false;
      return;
    }

    nav.push(
      MaterialPageRoute(
        builder:
            (_) => SpeechScoreScreen.fromState(
              sentence: word,
              state: state,
              isLastItem: state.isLastItem,
              congratsSoundAssetPath: 'assets/sounds/yahoo_flamingo_sound.mp3',
              onContinue: () {
                _isShowingScore = false;
                widget.onScoreResult?.call(
                  MixModeScoreResult.fromState(
                    target: word,
                    state: state,
                    type: 'fill-the-blank',
                  ),
                );
                // Deliberately no stopAll here: the score screen leaves audio
                // alone on the way out so the next mix-mode segment's own
                // playback isn't cut off.
                if (isMixModeLocal && widget.onComplete != null) {
                  widget.onComplete!();
                } else {
                  bloc.add(NextQuestion());
                }
              },
            ),
      ),
    );
  }

  Future<void> _speakWord(FillTheBlankItem item) async {
    final audio = item.audio;
    if (audio == null || audio.isEmpty) return;
    // Rewind first. Handing the player a source it is already playing is a
    // no-op on both platforms, so tapping the speaker part-way through the
    // audio would otherwise leave it running instead of reading it again.
    await SoundService.stop();
    await SoundService.playUrlAndWait(audio);
  }

  /// Auto-play the word audio once per fresh, visible question.
  void _speakCurrent(FillTheBlankLoaded state, {bool force = false}) {
    if (!widget.isVisible) return;
    if (showFlamingo) return; // let the intro finish first
    if (state.answerStatus != AnswerStatus.playing) return;
    if (!force && _lastSpokenIndex == state.currentItemIndex) return;
    _lastSpokenIndex = state.currentItemIndex;
    _speakWord(state.currentItem);
  }

  @override
  Widget build(BuildContext context) {
    scaler = ScreenScaler(context);
    final isMixModeLocal = widget.isMixMode;

    return CongratsOverlay(
      show: _showCongratsOverlay,
      pronunciationAudioUrl: _pronunciationAudioUrl,
      playWinnerSound: false,
      onAnimationComplete: () async {
        if (!mounted) return;
        setState(() => _showCongratsOverlay = false);

        if (_shouldMoveToNextAfterCongrats) {
          final bloc = context.read<FillTheBlankBloc>();
          await Future.delayed(const Duration(milliseconds: 200));
          if (!mounted) return;

          if (isMixModeLocal) {
            await SoundService.stopAll();
            widget.onComplete?.call();
          } else {
            bloc.add(NextQuestion());
          }

          setState(() => _shouldMoveToNextAfterCongrats = false);
        }
      },
      child: FlamingoOverlay(
        soundAssetPath: _introSoundPath,
        show: showFlamingo,
        onAnimationComplete: () {
          handleFlamingoAnimationComplete();
          // After the intro, read the current word once.
          final bloc = context.read<FillTheBlankBloc>();
          Future.delayed(const Duration(milliseconds: 400)).then((_) {
            if (!mounted || !widget.isVisible) return;
            final state = bloc.state;
            if (state is FillTheBlankLoaded) {
              _speakCurrent(state, force: true);
            }
          });
        },
        child: BlocListener<FillTheBlankBloc, FillTheBlankState>(
          listener: (context, state) {
            if (state is FillTheBlankLoaded) {
              if (state.answerStatus == AnswerStatus.playing) {
                _maybeShowIntro(state);
                _speakCurrent(state);
              } else if (state.answerStatus == AnswerStatus.correct &&
                  state.speechDone &&
                  widget.isVisible) {
                // Right answer alone isn't the end any more — the child first
                // reads the word into the mic, then we show what they scored.
                if (state.hasSpeechScore) {
                  _openScoreScreen(context, state);
                } else if (!_showCongratsOverlay) {
                  // The mic couldn't score (permission refused, network down).
                  // Fall back to the plain celebration so the child still moves
                  // on instead of staring at a dead mic.
                  setState(() {
                    _pronunciationAudioUrl = state.currentItem.audio;
                    _showCongratsOverlay = true;
                    _shouldMoveToNextAfterCongrats = true;
                  });
                }
              }
            } else if (state is FillTheBlankCompleted) {
              if (!(isMixModeLocal && widget.onComplete != null)) {
                Navigator.of(
                  context,
                  rootNavigator: true,
                ).pushNamedAndRemoveUntil('/home', (route) => false);
              }
            }
          },
          child: BlocBuilder<FillTheBlankBloc, FillTheBlankState>(
            builder: (context, state) {
              return Scaffold(
                backgroundColor: Colors.white,
                resizeToAvoidBottomInset: true,
                appBar:
                    widget.hideAppBar
                        ? null
                        : AppBar(
                          centerTitle: true,
                          title: Text(
                            widget.title ?? 'Write to Fill the Blank',
                            style: const TextStyle(
                              color: Color(0xFF2EABFB),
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
                                SoundService.stopAll();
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
                body: SafeArea(child: _buildBody(context, state)),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, FillTheBlankState state) {
    if (state is FillTheBlankLoading || state is FillTheBlankInitial) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state is FillTheBlankError) {
      return Center(child: Text(state.message));
    }
    if (state is! FillTheBlankLoaded) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: scaler.pa(20),
      child: _buildQuestionCard(context, state),
    );
  }

  /// The mic the child reads the finished word into, with the volume wave
  /// sitting directly above it. Replaces the option buttons once the answer is
  /// correct; reading it scores the pronunciation and then moves the game on.
  Widget _buildMicArea(BuildContext context, FillTheBlankLoaded state) {
    final bloc = context.read<FillTheBlankBloc>();
    final isListening = state.micState == FillTheBlankMicState.listening;
    final isProcessing = state.micState == FillTheBlankMicState.processing;
    final isPrompting = state.micPrompting;

    final micSize = scaler.w(70);

    final String label;
    if (isProcessing) {
      label = 'Processing...';
    } else if (isListening) {
      label = 'Listening...';
    } else {
      label = 'Tap to say';
    }

    // Eases in as it takes the option buttons' place: TweenAnimationBuilder
    // runs begin -> end once on first build, and `end` never changes after, so
    // later rebuilds (listening, processing) leave it settled at 1.
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeIn,
      builder:
          (context, t, child) => Opacity(
            opacity: t,
            child: Transform.scale(scale: 0.85 + 0.15 * t, child: child),
          ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Keeps its slot even when idle so the mic doesn't jump on tap. The
          // dots also stand in during the prompt, so the area isn't dead while
          // the child is being told what to do.
          AnimatedOpacity(
            opacity: isListening || isProcessing || isPrompting ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 180),
            child: IgnorePointer(
              child: SizedBox(
                width: scaler.screenWidth - scaler.w(48),
                child: VoiceVisualizer(
                  scaler: scaler,
                  dbStream: bloc.dbLevelStream,
                  isListening: isListening,
                ),
              ),
            ),
          ),
          SizedBox(height: scaler.h(8)),
          GestureDetector(
            onTap: () {
              if (isPrompting || isProcessing || state.speechDone) return;
              bloc.add(
                isListening
                    ? StopFillTheBlankListening()
                    : StartFillTheBlankListening(),
              );
            },
            // Dimmed while the prompt plays, then brightens as it hands over.
            child: AnimatedOpacity(
              opacity: isPrompting ? 0.4 : 1.0,
              duration: const Duration(milliseconds: 200),
              child: Container(
                width: micSize,
                height: micSize,
                decoration: BoxDecoration(
                  color: isListening ? const Color(0xFF0098FA) : Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.15),
                      blurRadius: scaler.r(8),
                      offset: Offset(0, scaler.h(4)),
                    ),
                  ],
                ),
                child:
                    isProcessing
                        ? Center(
                          child: CustomLoadingIndicator(
                            width: scaler.w(80),
                            height: scaler.h(80),
                          ),
                        )
                        : Center(
                          child: SvgPicture.asset(
                            isListening
                                ? 'assets/images/speech_icon.svg'
                                : 'assets/images/mic_icon.svg',
                            width: isListening ? scaler.w(34) : scaler.w(30),
                            height: isListening ? scaler.w(34) : scaler.w(35),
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
          SizedBox(height: scaler.h(10)),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 160),
            child: Text(
              label,
              key: ValueKey<String>(label),
              style: TextStyle(
                color: const Color(0xFF2E2E2E),
                fontSize: scaler.f(12),
                fontWeight: FontWeight.w500,
                fontFamily: 'Montserrat',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionCard(BuildContext context, FillTheBlankLoaded state) {
    final item = state.currentItem;
    final iconSize = scaler.w(52);

    return SingleChildScrollView(
      child: Column(
        children: [
          // The question card with the volume icon overhanging its bottom edge.
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              Container(
                width: double.infinity,
                // The bottom margin is the speaker icon's overhang, reserved so
                // the icon stays inside the Stack's bounds: Clip.none only stops
                // the paint being clipped, a child sitting outside its parent's
                // bounds is never hit tested at all.
                margin: EdgeInsets.only(top: scaler.s(20), bottom: iconSize / 2),
                padding: scaler.pa(20),
                decoration: BoxDecoration(
                  color: const Color(0xFFE6F5FF),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(scaler.r(120)),
                    topRight: Radius.circular(scaler.r(120)),
                    bottomLeft: Radius.circular(scaler.r(16)),
                    bottomRight: Radius.circular(scaler.r(16)),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0xFF94D4FF).withOpacity(0.56),
                      offset: const Offset(0, 8),
                      blurRadius: 0,
                    ),
                  ],
                ),
                child: SizedBox(
                  height: scaler.h(220),
                  child: Center(
                    child: CachedNetworkImage(
                      imageUrl: item.sample ?? '',
                      width: scaler.w(220),
                      height: scaler.w(220),
                      fit: BoxFit.contain,
                      placeholder:
                          (context, url) => SizedBox(
                            width: scaler.w(220),
                            height: scaler.w(220),
                            child: const Center(
                              child: CircularProgressIndicator(),
                            ),
                          ),
                      errorWidget:
                          (context, url, error) => const Icon(
                            Icons.error,
                            color: Colors.orange,
                            size: 48,
                          ),
                    ),
                  ),
                ),
              ),
              // Straddles the card's bottom edge: half over the card, half over
              // the margin reserved for it below.
              Positioned(
                bottom: 0,
                child: GestureDetector(
                  // The whole circle is the tap target. Without this the child
                  // decides, and neither the circle's decoration nor the padding
                  // Icon puts around its glyph hit tests itself — only the
                  // glyph's own 24x24 box would take taps.
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _speakWord(item),
                  child: Container(
                    width: iconSize,
                    height: iconSize,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(color: Color(0x1A000000), blurRadius: 8),
                      ],
                    ),
                    child: const Icon(MingCute.volume_fill),
                  ),
                ),
              ),
            ],
          ),
          // The icon's overhang is already reserved inside the Stack above, so
          // this is only the gap before the blanks.
          SizedBox(height: scaler.h(28)),
          // The blanks + tappable option buttons live outside the card.
          _BlankChoiceArea(
            key: ValueKey(
              'blanks-${state.currentItemIndex}-${state.inputRevision}',
            ),
            item: item,
            choices: state.choices,
            scaler: scaler,
            enabled:
                state.answerStatus == AnswerStatus.playing && !showFlamingo,
            onCompleted: (typed) {
              context.read<FillTheBlankBloc>().add(SubmitAnswer(typed));
            },
            // The options stay put while the "correct" sound plays, then give
            // way to the mic once the bloc reveals it.
            footer: state.micRevealed ? _buildMicArea(context, state) : null,
          ),
        ],
      ),
    );
  }
}

/// Renders the word as tiles and lets the child tap option buttons to fill the
/// `input` blanks (no keyboard). Options are the correct answer letters plus one
/// random distractor. Blanks fill left-to-right; when all are filled the answer
/// auto-submits. A used option dims and locks.
///
/// Recreated (fresh fill state) whenever its [key] changes — the screen keys it
/// by question index + retry revision.
class _BlankChoiceArea extends StatefulWidget {
  const _BlankChoiceArea({
    super.key,
    required this.item,
    required this.choices,
    required this.scaler,
    required this.enabled,
    required this.onCompleted,
    this.footer,
  });

  final FillTheBlankItem item;
  final List<String> choices;
  final ScreenScaler scaler;
  final bool enabled;
  final ValueChanged<List<String>> onCompleted;

  /// Shown in place of the option buttons when non-null (the mic, once the
  /// answer is correct).
  final Widget? footer;

  @override
  State<_BlankChoiceArea> createState() => _BlankChoiceAreaState();
}

class _BlankChoiceAreaState extends State<_BlankChoiceArea> {
  /// For each blank (in input order): the index into [widget.choices] placed
  /// there, or null while empty. Single source of truth — both the letter shown
  /// in a slot and whether an option is "used" are derived from it.
  late final List<int?> _slotChoice;
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    _slotChoice = List<int?>.filled(widget.item.inputCount, null);
  }

  /// The letter currently placed in [blank], or null when empty.
  String? _letterAt(int blank) {
    if (blank < 0 || blank >= _slotChoice.length) return null;
    final ci = _slotChoice[blank];
    return ci == null ? null : widget.choices[ci];
  }

  /// Whether option [choiceIndex] is placed in some blank (dimmed + locked).
  bool _isChoiceUsed(int choiceIndex) => _slotChoice.contains(choiceIndex);

  int? _firstEmptyBlank() {
    for (int i = 0; i < _slotChoice.length; i++) {
      if (_slotChoice[i] == null) return i;
    }
    return null;
  }

  void _onTapChoice(int choiceIndex) {
    if (_submitted || !widget.enabled) return;
    if (_isChoiceUsed(choiceIndex)) return;
    final blank = _firstEmptyBlank();
    if (blank == null) return;

    setState(() {
      _slotChoice[blank] = choiceIndex;
      if (_firstEmptyBlank() == null) _submitted = true;
    });

    if (_submitted) {
      widget.onCompleted(
        List<String>.generate(_slotChoice.length, (i) => _letterAt(i) ?? ''),
      );
    }
  }

  /// Tapping a filled slot clears it and frees its option again — allowed only
  /// while still choosing (before the answer is complete/submitted).
  void _onTapBlank(int blank) {
    if (_submitted || !widget.enabled) return;
    if (blank < 0 || blank >= _slotChoice.length) return;
    if (_slotChoice[blank] == null) return;
    setState(() => _slotChoice[blank] = null);
  }

  @override
  Widget build(BuildContext context) {
    final scaler = widget.scaler;
    return Column(
      children: [
        _buildBlanksRow(),
        SizedBox(height: scaler.h(55)),
        widget.footer ?? _buildChoicesRow(),
      ],
    );
  }

  Widget _buildBlanksRow() {
    final scaler = widget.scaler;
    final segments = widget.item.segments;
    final showFeedback = !widget.enabled;
    return FittedBox(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(segments.length, (i) {
          final seg = segments[i];
          return Padding(
            padding: EdgeInsets.symmetric(horizontal: scaler.w(4)),
            child:
                seg.isText
                    ? _buildTextTile(seg.value)
                    : _buildBlankTile(
                      widget.item.inputIndexes.indexOf(i),
                      showFeedback,
                    ),
          );
        }),
      ),
    );
  }

  Widget _buildTextTile(String letter) {
    return _TileBox(
      scaler: widget.scaler,
      filled: true,
      borderColor: const Color(0xFF0086EC),
      child: Text(letter, style: _letterStyle(Colors.white)),
    );
  }

  Widget _buildBlankTile(int inputOrdinal, bool showFeedback) {
    final letter = _letterAt(inputOrdinal);
    final hasLetter = letter != null && letter.isNotEmpty;

    if (!hasLetter) {
      return _TileBox(
        scaler: widget.scaler,
        borderColor: const Color(0xFF0086EC),
        dashedWhenEmpty: true,
        child: const SizedBox.shrink(),
      );
    }

    final answer =
        inputOrdinal < widget.item.answers.length
            ? widget.item.answers[inputOrdinal]
            : '';
    final isCorrectTile =
        letter.trim().toLowerCase() == answer.trim().toLowerCase();
    final isWrongTile = showFeedback && !isCorrectTile;

    final tile = _TileBox(
      scaler: widget.scaler,
      filled: !isWrongTile,
      wrong: isWrongTile,
      borderColor: isWrongTile ? Colors.red : const Color(0xFF0086EC),
      child: Text(
        letter,
        style: _letterStyle(isWrongTile ? Colors.red : Colors.white),
      ),
    );

    // While still choosing, tapping a filled slot clears it (deselect).
    if (!widget.enabled || _submitted) return tile;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _onTapBlank(inputOrdinal),
      child: tile,
    );
  }

  Widget _buildChoicesRow() {
    final scaler = widget.scaler;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(widget.choices.length, (i) {
        final used = _isChoiceUsed(i);
        return Padding(
          padding: EdgeInsets.symmetric(horizontal: scaler.w(8)),
          child: _ChoiceButton(
            letter: widget.choices[i],
            scaler: scaler,
            used: used,
            enabled: widget.enabled && !used && !_submitted,
            onTap: () => _onTapChoice(i),
          ),
        );
      }),
    );
  }

  TextStyle _letterStyle(Color color) => TextStyle(
    fontSize: widget.scaler.f(40),
    fontWeight: FontWeight.bold,
    color: color,
  );
}

/// A fixed-size, tappable option button showing a single letter, drawn as a
/// dashed outline to match the empty blanks it fills. Dims and stops responding
/// once [used].
class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton({
    required this.letter,
    required this.scaler,
    required this.used,
    required this.enabled,
    required this.onTap,
  });

  final String letter;
  final ScreenScaler scaler;
  final bool used;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final size = scaler.w(100);
    final radius = scaler.r(20);
    return Opacity(
      opacity: used ? 0.35 : 1.0,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(radius),
          child: SizedBox(
            width: size,
            height: size,
            child: Stack(
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(radius),
                    ),
                  ),
                ),
                // Same dashed outline the empty blanks use, so an option reads
                // as the letter that drops into one.
                Positioned.fill(
                  child: CustomPaint(
                    painter: _DashedRRectPainter(
                      color: const Color(0xFF0086EC),
                      strokeWidth: 1.5,
                      borderRadius: radius,
                      dashWidth: 3.0,
                      dashSpace: 2.0,
                    ),
                  ),
                ),
                // Centred the same way the letter slots centre theirs, so an
                // option and the blank it drops into sit identically.
                Positioned.fill(
                  child: Center(
                    child: Text(
                      letter,
                      style: TextStyle(
                        fontSize: scaler.f(58),
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF0086EC),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A single fixed-size letter tile: solid blue when [filled], white/red when
/// [wrong], or a dashed outline when [dashedWhenEmpty].
class _TileBox extends StatelessWidget {
  const _TileBox({
    required this.scaler,
    required this.child,
    required this.borderColor,
    this.filled = false,
    this.wrong = false,
    this.dashedWhenEmpty = false,
  });

  final ScreenScaler scaler;
  final Widget child;
  final Color borderColor;
  final bool filled;
  final bool wrong;
  final bool dashedWhenEmpty;

  @override
  Widget build(BuildContext context) {
    // Square, and both sides scale on width so the tile can't skew on devices
    // whose height ratio differs from their width ratio.
    final width = scaler.w(76);
    final height = scaler.w(76);
    final radius = scaler.r(20);

    if (dashedWhenEmpty) {
      return SizedBox(
        width: width,
        height: height,
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(radius),
                ),
              ),
            ),
            Positioned.fill(
              child: CustomPaint(
                painter: _DashedRRectPainter(
                  color: const Color(0xFF0086EC),
                  strokeWidth: 1.5,
                  borderRadius: radius,
                  dashWidth: 3.0,
                  dashSpace: 2.0,
                ),
              ),
            ),
            Positioned.fill(child: Center(child: child)),
          ],
        ),
      );
    }

    return Container(
      width: width,
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        color:
            wrong
                ? Colors.white
                : (filled
                    ? const Color(0xFF2EABFB).withOpacity(0.85)
                    : Colors.white.withOpacity(0.5)),
        border: Border.all(color: borderColor, width: 1.5),
        boxShadow: [
          if (wrong)
            const BoxShadow(
              color: Color(0xFFEC4A46),
              offset: Offset(0, 5),
              blurRadius: 0,
            )
          else
            const BoxShadow(
              color: Color(0xFF0081D5),
              offset: Offset(0, 5),
              blurRadius: 0,
            ),
        ],
      ),
      child: child,
    );
  }
}
