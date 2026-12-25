import 'dart:math';
import 'dart:ui' as ui;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:mingo_games/features/write_and_spell_the_letter/bloc/write_and_spell_bloc.dart';
import 'package:mingo_games/features/write_and_spell_the_letter/bloc/write_and_spell_event.dart';
import 'package:mingo_games/features/write_and_spell_the_letter/bloc/write_and_spell_state.dart';
import 'package:mingo_games/features/write_and_spell_the_letter/model/write_and_spell_item.dart';
import 'package:mingo_games/features/look_listen_and_trace/data/alphabet_svg_paths.dart';
import 'package:mingo_games/features/look_listen_and_trace/utils/svg_path_parser.dart';
import 'package:mingo_games/features/mix_mode/models/mix_mode_score_result.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/utils/sound_service.dart';
import 'package:mingo_games/utils/speech_evaluation_service.dart';
import 'package:mingo_games/utils/speech_feedback_helper.dart';
import 'package:mingo_games/widgets/custom_close_button.dart';
import 'package:mingo_games/widgets/custom_loading_indicator.dart';
import 'package:mingo_games/widgets/flamingo_overlay.dart';
import 'package:mingo_games/widgets/mixins/flamingo_mix_mode_mixin.dart';
import 'package:mingo_games/widgets/speech_score_screen.dart';
import 'package:mingo_games/core/constants/game_sound_constants.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Constants (matching look_listen_and_trace)
// ─────────────────────────────────────────────────────────────────────────────
const double _kCheckpointThreshold = 1.0;
const double _kCellSize = 6.0;
const double _kMaxDrawDistance = 50.0;
const String _kTracingFont = 'UTM Avo';

// =============================================================================
// Main Screen
// =============================================================================

class WriteAndSpellScreen extends StatefulWidget {
  const WriteAndSpellScreen({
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
  State<WriteAndSpellScreen> createState() => _WriteAndSpellScreenState();
}

class _WriteAndSpellScreenState extends State<WriteAndSpellScreen>
    with FlamingoMixModeMixin<WriteAndSpellScreen> {
  late ScreenScaler scaler;

  bool _isMicPressed = false;
  bool _isDimmed = false;
  bool _isHandlingCorrect = false;
  int _lastPlayedIndex = -1;

  final AudioPlayer _correctSoundPlayer = AudioPlayer();


  @override
  bool get isVisible => widget.isVisible;

  @override
  bool get isMixMode => widget.gameData != null;


  // ── Flamingo ─────────────────────────────────────────────────────────────

  void _onFlamingoComplete() {
    handleFlamingoAnimationComplete();
  }

  @override
  void handleFlamingoAnimationComplete() {
    super.handleFlamingoAnimationComplete();
    // Game starts automatically via BLoC on load
  }

  // ── Phase transition audio ────────────────────────────────────────────────

  Future<void> _playCorrectSound() async {
    try {
      await _correctSoundPlayer.stop();
      await _correctSoundPlayer.play(AssetSource('sounds/correct.mp3'));
    } catch (_) {}
  }

  Future<void> _playPromptAudio(String url) async {
    if (url.isEmpty || !mounted) return;
    setState(() => _isDimmed = true);
    await SoundService.playUrlAndWait(url, timeout: const Duration(seconds: 15));
    if (!mounted) return;
    setState(() => _isDimmed = false);
  }

  // ── Speech correct handler (mirrors SayTheSentence) ──────────────────────

  Future<void> _handleCorrectAnswer(
    BuildContext context,
    WriteAndSpellLoaded state,
    WriteAndSpellBloc bloc,
    NavigatorState nav,
    ModalRoute? hostRoute,
  ) async {
    if (_isHandlingCorrect) return;
    _isHandlingCorrect = true;

    await SoundService.stop();
    await SoundService.stopPrompt();

    final letterAudio = state.currentItem.letterAudio;
    if (letterAudio.isNotEmpty) {
      await SoundService.playPromptUrlAndWait(letterAudio);
    }

    if (!mounted || hostRoute == null || !hostRoute.isActive) return;

    await SoundService.playAndWait('assets/sounds/winner-game-sound.mp3');
    if (!mounted || !hostRoute.isActive) return;

    await Future.delayed(const Duration(seconds: 1));
    if (!mounted || !hostRoute.isActive) return;

    final compliments = GameSoundConstants.speechCompliments;
    await SoundService.playAndWait(
      compliments[Random().nextInt(compliments.length)],
    );
    if (!mounted || !hostRoute.isActive) return;

    // Build a minimal SayTheSentenceItem-like state to reuse SpeechScoreScreen
    nav.push(
      MaterialPageRoute(
        builder:
            (_) => SpeechScoreScreen.fromState(
              sentence: state.currentItem.spokenTarget,
              state: _buildSpeechScoreState(state),
              isLastItem:
                  state.currentIndex == state.items.length - 1,
              congratsSoundAssetPath: 'assets/sounds/yahoo_flamingo_sound.mp3',
              onContinue: () {
                widget.onScoreResult?.call(
                  MixModeScoreResult.fromSpeech(
                    target: state.currentItem.spokenTarget,
                    userAnswer: null,
                    overallScore: state.overallScore,
                    pronunciationScore: state.pronunciationScore,
                    fluencyScore: state.fluencyScore,
                    integrityScore: state.integrityScore,
                    rhythmScore: state.rhythmScore,
                    detailedResult: state.evaluationResult,
                    audioUrl: state.audioEvaluationUrl,
                  ),
                );
                if (widget.onComplete != null) {
                  widget.onComplete!();
                } else {
                  bloc.add(AdvanceToNextItem());
                }
              },
            ),
      ),
    );
  }

  /// Converts WriteAndSpellLoaded fields into a duck-typed map for
  /// SpeechScoreScreen.fromState (which reads SayTheSentenceLoaded fields).
  dynamic _buildSpeechScoreState(WriteAndSpellLoaded state) {
    // SpeechScoreScreen.fromState accepts a SayTheSentenceLoaded; we mirror
    // the fields it reads via a compatible object.
    return _SpeechScoreStateAdapter(
      sentence: state.currentItem.spokenTarget,
      evaluationResult: state.evaluationResult,
      overallScore: state.overallScore,
      pronunciationScore: state.pronunciationScore,
      fluencyScore: state.fluencyScore,
      integrityScore: state.integrityScore,
      rhythmScore: state.rhythmScore,
      audioEvaluationUrl: state.audioEvaluationUrl,
    );
  }

  // ── Widget lifecycle ──────────────────────────────────────────────────────

  @override
  void didUpdateWidget(WriteAndSpellScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    handleVisibilityChange(oldWidget.isVisible, widget.isVisible);
    if (!widget.isVisible && oldWidget.isVisible) {
      SoundService.stop();
    }
  }

  @override
  void dispose() {
    if (!isMixMode) SoundService.stop();
    _correctSoundPlayer.dispose();
    super.dispose();
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    scaler = ScreenScaler(context);

    return BlocProvider(
      create:
          (_) =>
              WriteAndSpellBloc()
                ..add(LoadWriteAndSpell(gameData: widget.gameData)),
      child: FlamingoOverlay(
        soundAssetPath: 'assets/sounds/look-listen-and-trace.mp3',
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
                      widget.title ?? 'Write and Spell the Letter',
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
                          ).pushNamedAndRemoveUntil('/home', (r) => false);
                        },
                      ),
                    ),
                  ),
          body: SafeArea(
            child: BlocConsumer<WriteAndSpellBloc, WriteAndSpellState>(
              listener: _onStateChange,
              builder: _buildBody,
            ),
          ),
        ),
      ),
    );
  }

  // ── State listener ────────────────────────────────────────────────────────

  void _onStateChange(BuildContext context, WriteAndSpellState state) {
    if (state is WriteAndSpellCompleted) {
      SoundService.stop();
      Navigator.of(
        context,
        rootNavigator: true,
      ).pushNamedAndRemoveUntil('/home', (r) => false);
      return;
    }

    if (state is WriteAndSpellLoaded) {
      if (state.speechResult == SpeechResult.none) {
        _isHandlingCorrect = false;
      }

      // Show flamingo on first item
      final shouldShowFlamingo =
          isMixMode
              ? !hasShownFlamingo
              : (!hasShownFlamingo && state.currentIndex == 0);
      checkAndShowFlamingoOnLoad(shouldShow: shouldShowFlamingo);

      // Auto-play prompt audio when entering Phase 2
      if (state.phase == GamePhase.saying &&
          !state.speechResult.isAnswered &&
          _lastPlayedIndex != state.currentIndex &&
          isVisible &&
          !showFlamingo) {
        _lastPlayedIndex = state.currentIndex;
        final promptAudio = state.currentItem.promptAudio;
        if (promptAudio.isNotEmpty) {
          Future.delayed(const Duration(milliseconds: 300), () {
            if (mounted) _playPromptAudio(promptAudio);
          });
        }
      }

      if (state.speechResult == SpeechResult.correct) {
        final bloc = context.read<WriteAndSpellBloc>();
        final nav = Navigator.of(context, rootNavigator: true);
        final hostRoute = ModalRoute.of(context);
        _handleCorrectAnswer(context, state, bloc, nav, hostRoute);
      }
    }
  }

  // ── Body builder ──────────────────────────────────────────────────────────

  Widget _buildBody(BuildContext context, WriteAndSpellState state) {
    if (state is WriteAndSpellLoading) return _buildLoading();
    if (state is WriteAndSpellError) return _buildError(state.message);

    if (state is WriteAndSpellLoaded) {
      return Padding(
        padding: EdgeInsets.fromLTRB(
          scaler.w(16),
          scaler.h(8),
          scaler.w(16),
          scaler.h(16),
        ),
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: const Color(0xFFDAF1FF),
            borderRadius: BorderRadius.circular(scaler.r(24)),
            border: Border.all(color: const Color(0xFF90D4F5), width: 2),
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            child: KeyedSubtree(
              key: ValueKey('${state.currentIndex}_${state.phase.name}'),
              child:
                  state.phase == GamePhase.tracing
                      ? _TracingPhaseWidget(
                        key: ValueKey(
                          'trace_${state.currentIndex}',
                        ),
                        item: state.currentItem,
                        onCompleted: () {
                          _playCorrectSound();
                          context
                              .read<WriteAndSpellBloc>()
                              .add(TracingCompleted());
                        },
                      )
                      : _SayingPhaseWidget(
                        key: ValueKey('say_${state.currentIndex}'),
                        item: state.currentItem,
                        state: state,
                        isDimmed: _isDimmed,
                        isMicPressed: _isMicPressed,
                        showFlamingo: showFlamingo,
                        onMicPressedDown: () =>
                            setState(() => _isMicPressed = true),
                        onMicPressedUp: () =>
                            setState(() => _isMicPressed = false),
                        onMicTap: () {
                          final bloc = context.read<WriteAndSpellBloc>();
                          final s = state;
                          if (s.speechResult == SpeechResult.incorrect) {
                            bloc.add(WasRetryListening());
                          } else if (s.micState == MicState.idle &&
                              s.speechResult == SpeechResult.none) {
                            bloc.add(WasStartListening());
                          } else if (s.micState == MicState.listening) {
                            bloc.add(WasStopListening());
                          }
                        },
                        onPlayPromptAudio: () {
                          if (state.currentItem.promptAudio.isNotEmpty) {
                            _playPromptAudio(state.currentItem.promptAudio);
                          }
                        },
                      ),
            ),
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildLoading() {
    return const Center(child: CircularProgressIndicator());
  }

  Widget _buildError(String message) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(scaler.w(32)),
        child: Text(
          message,
          style: TextStyle(fontSize: scaler.f(16), color: Colors.black54),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

// =============================================================================
// Phase 1 — Tracing Widget
// =============================================================================

class _TracingPhaseWidget extends StatefulWidget {
  const _TracingPhaseWidget({
    super.key,
    required this.item,
    required this.onCompleted,
  });

  final WriteAndSpellItem item;
  final VoidCallback onCompleted;

  @override
  State<_TracingPhaseWidget> createState() => _TracingPhaseWidgetState();
}

class _TracingPhaseWidgetState extends State<_TracingPhaseWidget> {
  @override
  Widget build(BuildContext context) {
    final scaler = ScreenScaler(context);
    final item = widget.item;

    return Column(
      children: [
        SizedBox(height: scaler.h(24)),
        // Letter cards header - show only targetLetter (preserving case)
        _LetterCardsRow(displayText: item.targetLetter, scaler: scaler),
        SizedBox(height: scaler.h(16)),
        // Tracing canvas
        Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: scaler.w(24)),
            child: _TracingCanvas(
              key: ValueKey('canvas_${item.targetLetter}'),
              letter: item.targetLetter,
              svgPaths: getSvgPathsFor(item.targetLetter),
              onCompleted: widget.onCompleted,
            ),
          ),
        ),
        SizedBox(height: scaler.h(16)),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Letter Cards Row (M, m like in mockup)
// ─────────────────────────────────────────────────────────────────────────────

class _LetterCardsRow extends StatelessWidget {
  const _LetterCardsRow({
    required this.displayText,
    required this.scaler,
    this.cardWidth,
    this.cardHeight,
    this.fontSize,
    this.borderRadius,
    this.borderWidth,
  });

  final String displayText;
  final ScreenScaler scaler;
  final double? cardWidth;
  final double? cardHeight;
  final double? fontSize;
  final double? borderRadius;
  final double? borderWidth;

  @override
  Widget build(BuildContext context) {
    final w = cardWidth ?? scaler.w(52);
    final h = cardHeight ?? scaler.h(52);
    final f = fontSize ?? scaler.f(24);
    final r = borderRadius ?? scaler.r(10);
    final bw = borderWidth ?? 1.5;

    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(displayText.length, (i) {
        return Container(
          margin: EdgeInsets.symmetric(horizontal: scaler.w(6)),
          width: w,
          height: h,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(r),
            border: Border.all(color: const Color(0xFF90D4F5), width: bw),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0098FA).withValues(alpha: 0.12),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
              BoxShadow(
                color: Colors.black.withOpacity(0.06),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Center(
            child: Text(
              displayText[i],
              style: TextStyle(
                fontSize: f,
                fontWeight: FontWeight.w900,
                color: const Color(0xFF0098FA),
              ),
            ),
          ),
        );
      }),
    );
  }
}

// =============================================================================
// Tracing Canvas (extracted from look_listen_and_trace — same logic)
// =============================================================================

class _TracingCanvas extends StatefulWidget {
  const _TracingCanvas({
    super.key,
    required this.letter,
    this.svgPaths,
    required this.onCompleted,
  });

  final String letter;
  final List<String>? svgPaths;
  final VoidCallback onCompleted;

  @override
  State<_TracingCanvas> createState() => _TracingCanvasState();
}

class _TracingCanvasState extends State<_TracingCanvas>
    with TickerProviderStateMixin {
  final _detector = _LetterCoverageDetector();

  _SvgLetterDetector? _svgDetector;
  final List<Path> _scaledPaths = [];
  int _currentStrokeIndex = 0;
  List<bool> _strokeCompleted = [];
  List<List<bool>> _visitedPerStroke = [];

  final List<List<Offset>> _strokes = [];
  List<Offset> _currentStroke = [];

  List<Offset> _checkpoints = [];
  List<bool> _visitedStatus = [];
  List<Offset> _errorCheckpoints = [];
  List<bool> _errorVisitedStatus = [];

  static const double _kErrorResetThreshold = 0.25;

  bool _isDone = false;
  bool _detectorReady = false;
  bool _hasError = false;
  bool _strokeTransitioning = false;
  bool _completionFired = false;

  late AnimationController _shakeController;
  late Animation<double> _shakeAnimation;
  late AnimationController _arrowBlinkController;

  final AudioPlayer _traceSoundPlayer = AudioPlayer();
  final AudioPlayer _correctSoundPlayer = AudioPlayer();

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _shakeAnimation = Tween<double>(begin: 0.0, end: 4.0 * pi).animate(
      CurvedAnimation(parent: _shakeController, curve: Curves.linear),
    );
    _arrowBlinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _shakeController.dispose();
    _arrowBlinkController.dispose();
    _detector.dispose();
    _traceSoundPlayer.dispose();
    _correctSoundPlayer.dispose();
    super.dispose();
  }

  void _initDetector(Size size) {
    if (_detectorReady) return;
    _detectorReady = true;

    if (widget.svgPaths != null) {
      _scaledPaths.clear();
      final scale = min(size.width / 100.0, size.height / 100.0);
      final offsetX = (size.width - 100.0 * scale) / 2.0;
      final offsetY = (size.height - 100.0 * scale) / 2.0;

      for (final pStr in widget.svgPaths!) {
        _scaledPaths.add(
          SvgPathParser.parse(
            pStr,
            scaleX: scale,
            scaleY: scale,
            offsetX: offsetX,
            offsetY: offsetY,
            jitter: 4.5,
          ),
        );
      }
      _svgDetector = _SvgLetterDetector.fromPaths(_scaledPaths);
      _currentStrokeIndex = 0;
      _strokeCompleted = List<bool>.filled(_scaledPaths.length, false);
      _visitedPerStroke =
          _svgDetector!.checkpointsPerStroke
              .map((pts) => List<bool>.filled(pts.length, false))
              .toList();
      return;
    }

    _detector.initialize(letter: widget.letter, size: size).then((_) {
      if (!mounted) return;
      final skeletonData = _detector.buildSkeletonData();
      _checkpoints = skeletonData.checkpoints;
      _visitedStatus = List<bool>.filled(_checkpoints.length, false);
      _errorCheckpoints = skeletonData.errorCheckpoints;
      _errorVisitedStatus = List<bool>.filled(_errorCheckpoints.length, false);
      setState(() {});
    });
  }

  void _markVisited(Offset point) {
    final scaler = ScreenScaler(context);
    final visitDistance = scaler.s(35);
    bool hasChanges = false;

    if (widget.svgPaths != null) {
      if (_currentStrokeIndex >= _visitedPerStroke.length) return;
      final pts = _svgDetector!.checkpointsPerStroke[_currentStrokeIndex];
      final visited = _visitedPerStroke[_currentStrokeIndex];
      int target = -1;
      for (int i = 0; i < visited.length; i++) {
        if (!visited[i]) {
          target = i;
          break;
        }
      }
      if (target != -1) {
        for (int i = target; i < min(pts.length, target + 5); i++) {
          if ((pts[i] - point).distance < visitDistance * 1.2) {
            for (int j = target; j <= i; j++) visited[j] = true;
            hasChanges = true;
            break;
          }
        }
      }
      if (hasChanges && mounted) setState(() {});
      return;
    }

    if (_checkpoints.isEmpty) return;
    for (int i = 0; i < _checkpoints.length; i++) {
      if (_visitedStatus[i]) continue;
      if ((_checkpoints[i] - point).distance < visitDistance) {
        _visitedStatus[i] = true;
        hasChanges = true;
      }
    }
    for (int i = 0; i < _errorCheckpoints.length; i++) {
      if (_errorVisitedStatus[i]) continue;
      if ((_errorCheckpoints[i] - point).distance < visitDistance * 0.8) {
        _errorVisitedStatus[i] = true;
        hasChanges = true;
      }
    }
    if (hasChanges && mounted) setState(() {});
  }

  void _onPanStart(DragStartDetails d) {
    if (_isDone || _hasError || _strokeTransitioning) return;

    bool isNear = false;
    if (widget.svgPaths != null) {
      final pts = _svgDetector!.checkpointsPerStroke[_currentStrokeIndex];
      if (pts.isNotEmpty) {
        isNear = (d.localPosition - pts[0]).distance <= 60.0;
      }
    } else {
      isNear = _detector.isPointNearLetter(d.localPosition);
    }
    if (!isNear) return;

    setState(() => _currentStroke = [d.localPosition]);
    _playTraceSound();
    _markVisited(d.localPosition);
    _refreshCompletion();
  }

  void _onPanUpdate(DragUpdateDetails d) {
    if (_isDone || _hasError) return;

    bool isNear = false;
    if (widget.svgPaths != null) {
      final pts = _svgDetector!.checkpointsPerStroke[_currentStrokeIndex];
      final visited = _visitedPerStroke[_currentStrokeIndex];
      int target = visited.indexWhere((e) => !e);
      if (target == -1) target = visited.length - 1;
      if (pts.isNotEmpty) {
        isNear = (d.localPosition - pts[target]).distance <= 80.0;
      }
    } else {
      isNear = _detector.isPointNearLetter(d.localPosition);
    }
    if (!isNear) return;

    setState(() => _currentStroke.add(d.localPosition));
    _markVisited(d.localPosition);
    _refreshCompletion();
  }

  void _onPanEnd(DragEndDetails d) {
    if (_hasError) return;
    setState(() {
      if (widget.svgPaths != null) {
        if (!_isDone && _currentStrokeIndex < _visitedPerStroke.length) {
          final visited = _visitedPerStroke[_currentStrokeIndex];
          final pct =
              visited.isEmpty
                  ? 0.0
                  : visited.where((e) => e).length / visited.length;
          if (pct < _kCheckpointThreshold) {
            for (int i = 0; i < visited.length; i++) visited[i] = false;
            _strokes.clear();
          }
        }
      } else {
        if (_currentStroke.length > 2) {
          _strokes.add(List.from(_currentStroke));
        }
      }
      _currentStroke.clear();
    });
  }

  void _refreshCompletion() {
    setState(() {});

    if (widget.svgPaths != null) {
      if (_currentStrokeIndex >= _strokeCompleted.length) return;
      final visited = _visitedPerStroke[_currentStrokeIndex];
      final pct =
          visited.isEmpty ? 0.0 : visited.where((e) => e).length / visited.length;

      if (pct >= _kCheckpointThreshold) {
        _strokeCompleted[_currentStrokeIndex] = true;
        _currentStroke.clear();
        _strokes.clear();
        _currentStrokeIndex++;

        if (_currentStrokeIndex < _scaledPaths.length) {
          _strokeTransitioning = true;
          Future.delayed(const Duration(milliseconds: 500), () {
            if (mounted) setState(() => _strokeTransitioning = false);
          });
        }

        if (_currentStrokeIndex >= _scaledPaths.length && !_isDone) {
          setState(() => _isDone = true);
          _fireCompletion();
        }
      }
      return;
    }

    // Error check
    if (_errorCheckpoints.isNotEmpty && !_hasError) {
      final errPct =
          _errorVisitedStatus.where((e) => e).length /
          _errorCheckpoints.length;
      if (errPct >= _kErrorResetThreshold) {
        _triggerErrorAndReset();
        return;
      }
    }
    if (_hasError) return;

    final pct =
        _checkpoints.isEmpty
            ? 0.0
            : _visitedStatus.where((e) => e).length / _visitedStatus.length;
    if (pct >= _kCheckpointThreshold && !_isDone) {
      setState(() => _isDone = true);
      _fireCompletion();
    }
  }

  void _fireCompletion() {
    if (_completionFired) return;
    _completionFired = true;
    Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted) widget.onCompleted();
    });
  }

  void _triggerErrorAndReset() async {
    if (!mounted) return;
    setState(() => _hasError = true);
    _shakeController.forward(from: 0.0);
    await Future.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    _resetTracing();
  }

  void _resetTracing() {
    if (!mounted) return;
    setState(() {
      _strokes.clear();
      _currentStroke.clear();
      if (widget.svgPaths != null) {
        _currentStrokeIndex = 0;
        _strokeCompleted = List<bool>.filled(_scaledPaths.length, false);
        _visitedPerStroke =
            _svgDetector!.checkpointsPerStroke
                .map((pts) => List<bool>.filled(pts.length, false))
                .toList();
      } else {
        _visitedStatus = List<bool>.filled(_checkpoints.length, false);
        _errorVisitedStatus = List<bool>.filled(
          _errorCheckpoints.length,
          false,
        );
      }
      _hasError = false;
      _isDone = false;
    });
  }

  Future<void> _playTraceSound() async {
    try {
      await _traceSoundPlayer.stop();
      await _traceSoundPlayer.play(AssetSource('sounds/trace-sound.mp4'));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        _initDetector(size);

        final content = AnimatedBuilder(
          animation: _arrowBlinkController,
          builder: (context, _) {
            return GestureDetector(
              onPanStart: _onPanStart,
              onPanUpdate: _onPanUpdate,
              onPanEnd: _onPanEnd,
              child:
                  widget.svgPaths != null
                      ? CustomPaint(
                        painter: _SvgTracingPainter(
                          svgPaths: _scaledPaths,
                          strokes: _strokes,
                          currentStroke: _currentStroke,
                          currentStrokeIndex: _currentStrokeIndex,
                          strokeCompleted: _strokeCompleted,
                          strokeTransitioning: _strokeTransitioning,
                          isDone: _isDone,
                          repaint: _arrowBlinkController,
                          blinkProgress: _arrowBlinkController.value,
                        ),
                        size: Size.infinite,
                      )
                      : CustomPaint(
                        painter: _TracingPainter(
                          letter: widget.letter,
                          strokes: _strokes,
                          currentStroke: _currentStroke,
                          isDone: _isDone,
                          hasError: _hasError,
                        ),
                        size: Size.infinite,
                      ),
            );
          },
        );

        return AnimatedBuilder(
          animation: _shakeAnimation,
          builder: (context, child) {
            final offset = sin(_shakeAnimation.value) * 6.0;
            return Transform.translate(
              offset: Offset(offset, 0),
              child: child,
            );
          },
          child: content,
        );
      },
    );
  }
}

// =============================================================================
// Phase 2 — Saying Widget
// =============================================================================

class _SayingPhaseWidget extends StatelessWidget {
  const _SayingPhaseWidget({
    super.key,
    required this.item,
    required this.state,
    required this.isDimmed,
    required this.isMicPressed,
    required this.showFlamingo,
    required this.onMicPressedDown,
    required this.onMicPressedUp,
    required this.onMicTap,
    required this.onPlayPromptAudio,
  });

  final WriteAndSpellItem item;
  final WriteAndSpellLoaded state;
  final bool isDimmed;
  final bool isMicPressed;
  final bool showFlamingo;
  final VoidCallback onMicPressedDown;
  final VoidCallback onMicPressedUp;
  final VoidCallback onMicTap;
  final VoidCallback onPlayPromptAudio;

  @override
  Widget build(BuildContext context) {
    final scaler = ScreenScaler(context);
    final isMultiLetter = item.targetLetter.length > 1;
    final cardW = scaler.w(isMultiLetter ? 72 : 116);
    final cardH = scaler.h(isMultiLetter ? 72 : 116);
    final fontS = scaler.f(isMultiLetter ? 40 : 68);
    final radius = scaler.r(isMultiLetter ? 16 : 24);

    return Stack(
      fit: StackFit.expand,
      children: [
        // ── Cloud pattern background ──────────────────────────────────────
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: SizedBox(
            height: scaler.h(140),
            child: SvgPicture.asset(
              'assets/images/cloud-pattern.svg',
              fit: BoxFit.fill,
            ),
          ),
        ),

        // ── Main content ─────────────────────────────────────────────────
        Padding(
          padding: EdgeInsets.fromLTRB(
            scaler.w(20),
            scaler.h(20),
            scaler.w(20),
            scaler.h(16),
          ),
          child: Column(
            children: [
              // Flamingo and its speech bubble grouped together in a Stack
              SizedBox(
                height: scaler.h(230),
                width: double.infinity,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Flamingo image - perched on the left
                    Positioned(
                      left: scaler.w(-6),
                      top: scaler.h(56),
                      child: Image.asset(
                        'assets/images/new-flamingo.png',
                        height: scaler.h(162),
                        fit: BoxFit.contain,
                      ),
                    ),
                    // Centered content column (Bubble + Letter Card centered in card)
                    Align(
                      alignment: Alignment.topCenter,
                      child: Padding(
                        padding: EdgeInsets.only(top: scaler.h(6)),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            _WhatLetterBubble(
                              scaler: scaler,
                              onTap: onPlayPromptAudio,
                            ),
                            SizedBox(height: scaler.h(12)),
                            _LetterCardsRow(
                              displayText: item.targetLetter,
                              scaler: scaler,
                              cardWidth: cardW,
                              cardHeight: cardH,
                              fontSize: fontS,
                              borderRadius: radius,
                              borderWidth: 2.5,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(flex: 2),
              // "It's letter M" answer bubble (preserving case)
              _AnswerBubble(
                letter: item.targetLetter,
                scaler: scaler,
                evaluationResult: state.evaluationResult,
                isCorrect: state.speechResult == SpeechResult.correct,
              ),
              const Spacer(flex: 1),
              // Microphone button
              if (!showFlamingo && !isDimmed &&
                  state.speechResult != SpeechResult.correct)
                _MicrophoneButton(
                  micState: state.micState,
                  isMicPressed: isMicPressed,
                  scaler: scaler,
                  onPressedDown: onMicPressedDown,
                  onPressedUp: onMicPressedUp,
                  onTap: onMicTap,
                )
              else
                // Keep space for layout consistency
                SizedBox(height: scaler.h(98)),
              SizedBox(height: scaler.h(8)),
            ],
          ),
        ),

        // Dim overlay when audio playing
        IgnorePointer(
          child: AnimatedOpacity(
            opacity: isDimmed ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 300),
            child: Container(color: Colors.black.withOpacity(0.4)),
          ),
        ),
      ],
    );
  }
}

class _WhatLetterBubble extends StatelessWidget {
  const _WhatLetterBubble({
    required this.scaler,
    required this.onTap,
  });

  final ScreenScaler scaler;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFF0098FA),
              borderRadius: BorderRadius.circular(scaler.r(20)),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0098FA).withValues(alpha: 0.2),
                  blurRadius: 0,
                  offset: const Offset(4, 4),
                ),
              ],
            ),
            padding: EdgeInsets.symmetric(
              horizontal: scaler.w(16),
              vertical: scaler.h(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.volume_up_rounded,
                  color: Colors.white,
                  size: scaler.s(24),
                ),
                SizedBox(width: scaler.w(7)),
                Text(
                  'What letter is it?',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: scaler.f(20),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            bottom: -scaler.h(11),
            left: scaler.w(22),
            child: CustomPaint(
              painter: _BubbleTailPainter(color: const Color(0xFF0098FA)),
              size: Size(scaler.w(18), scaler.h(12)),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// "It's letter M" answer bubble (white speech bubble, bottom)
// ─────────────────────────────────────────────────────────────────────────────

class _AnswerBubble extends StatelessWidget {
  const _AnswerBubble({
    required this.letter,
    required this.scaler,
    this.evaluationResult,
    required this.isCorrect,
  });

  final String letter;
  final ScreenScaler scaler;
  final List<dynamic>? evaluationResult;
  final bool isCorrect;

  @override
  Widget build(BuildContext context) {
    final List<TextSpan> letterSpans =
        isCorrect
            ? SpeechFeedbackHelper.buildSpeechFeedbackSpans(
              sentence: letter,
              userAnswer: letter,
              status: SpeechFeedbackStatus.correct,
              evaluationResult: evaluationResult?.cast<SpeechEvalWord>(),
            )
            : [];

    final double cloudWidth = (scaler.w(300)).clamp(220.0, 340.0);

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        SvgPicture.asset(
          'assets/images/cloud-txt2.svg',
          width: cloudWidth,
          fit: BoxFit.contain,
        ),
        Positioned.fill(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              scaler.w(28),
              scaler.h(34),
              scaler.w(28),
              scaler.h(14),
            ),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: RichText(
                  textAlign: TextAlign.center,
                  text: TextSpan(
                    style: TextStyle(
                      fontSize: scaler.f(28),
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0098FA),
                      fontFamily: 'Outfit',
                    ),
                    children: [
                      const TextSpan(text: "It's letter "),
                      if (isCorrect)
                        WidgetSpan(
                          alignment: PlaceholderAlignment.baseline,
                          baseline: TextBaseline.alphabetic,
                          child: TweenAnimationBuilder<double>(
                            key: ValueKey('correct_$letter'),
                            tween: Tween<double>(begin: 0.0, end: 1.0),
                            duration: const Duration(milliseconds: 500),
                            curve: Curves.easeOutBack,
                            builder: (context, value, child) {
                              return Transform.translate(
                                offset: Offset(0, scaler.h(20) * (1.0 - value)),
                                child: Opacity(
                                  opacity: value.clamp(0.0, 1.0),
                                  child: child,
                                ),
                              );
                            },
                            child: RichText(
                              text: TextSpan(
                                style: TextStyle(
                                  decoration: TextDecoration.underline,
                                  decorationColor: const Color(0xFF0098FA),
                                  fontWeight: FontWeight.w800,
                                  fontSize: scaler.f(32),
                                  fontFamily: 'Outfit',
                                ),
                                children:
                                    letterSpans.isNotEmpty
                                        ? letterSpans
                                        : [
                                          TextSpan(
                                            text: letter,
                                            style: const TextStyle(
                                              color: Color(0xFF0098FA),
                                            ),
                                          ),
                                        ],
                              ),
                            ),
                          ),
                        )
                      else
                        TextSpan(
                          text: '___',
                          style: TextStyle(
                            color: const Color(0xFF0098FA),
                            decoration: TextDecoration.underline,
                            decorationColor: const Color(0xFF0098FA),
                            fontWeight: FontWeight.w800,
                            fontSize: scaler.f(32),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Microphone Button
// ─────────────────────────────────────────────────────────────────────────────

class _MicrophoneButton extends StatelessWidget {
  const _MicrophoneButton({
    required this.micState,
    required this.isMicPressed,
    required this.scaler,
    required this.onPressedDown,
    required this.onPressedUp,
    required this.onTap,
  });

  final MicState micState;
  final bool isMicPressed;
  final ScreenScaler scaler;
  final VoidCallback onPressedDown;
  final VoidCallback onPressedUp;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color bgColor;
    final Widget iconChild;

    if (micState == MicState.processing) {
      bgColor = Colors.white;
      iconChild = Center(
        child: CustomLoadingIndicator(
          width: scaler.w(80),
          height: scaler.h(80),
        ),
      );
    } else if (micState == MicState.listening) {
      bgColor = const Color(0xFF0098FA);
      iconChild = Center(
        child: SvgPicture.asset(
          'assets/images/speech_icon.svg',
          width: scaler.w(34),
          height: scaler.h(34),
          colorFilter:
              const ColorFilter.mode(Colors.white, BlendMode.srcIn),
        ),
      );
    } else {
      bgColor = Colors.white;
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

    final String label;
    if (micState == MicState.processing) {
      label = 'Processing...';
    } else if (micState == MicState.listening) {
      label = 'Listening...';
    } else {
      label = 'Tap to say';
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTapDown: (_) => onPressedDown(),
          onTapUp: (_) => onPressedUp(),
          onTapCancel: onPressedUp,
          onTap: onTap,
          child: AnimatedScale(
            scale: isMicPressed ? 1.12 : 1.0,
            duration: const Duration(milliseconds: 150),
            child: Container(
              width: scaler.w(70),
              height: scaler.h(70),
              decoration: BoxDecoration(
                color: bgColor,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0098FA).withValues(alpha: 0.25),
                    blurRadius: 16,
                    spreadRadius: 4,
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: iconChild,
            ),
          ),
        ),
        SizedBox(height: scaler.h(8)),
        Text(
          label,
          style: TextStyle(
            fontSize: scaler.f(12),
            color: const Color(0xFF2E2E2E),
          ),
        ),
      ],
    );
  }
}

class _BubbleTailPainter extends CustomPainter {
  final Color color;
  const _BubbleTailPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_BubbleTailPainter old) => old.color != color;
}

// =============================================================================
// Speech Score Adapter — lets SpeechScoreScreen.fromState accept our state
// =============================================================================

class _SpeechScoreStateAdapter {
  _SpeechScoreStateAdapter({
    required this.sentence,
    this.evaluationResult,
    this.overallScore,
    this.pronunciationScore,
    this.fluencyScore,
    this.integrityScore,
    this.rhythmScore,
    this.audioEvaluationUrl,
  });

  final String sentence;
  final List<dynamic>? evaluationResult;
  final double? overallScore;
  final double? pronunciationScore;
  final double? fluencyScore;
  final double? integrityScore;
  final double? rhythmScore;
  final String? audioEvaluationUrl;
}

// =============================================================================
// Coverage Detector (copied from look_listen_and_trace — same logic)
// =============================================================================

class _LetterCoverageDetector {
  final Set<int> _letterCells = {};
  final Set<int> _errorCells = {};
  bool _initialized = false;
  bool _disposed = false;
  int _gridCols = 0;
  int _gridRows = 0;
  Size _size = Size.zero;

  Future<void> initialize({
    required String letter,
    required Size size,
  }) async {
    if (_initialized || _disposed || size == Size.zero) return;
    _size = size;
    _gridCols = max(1, (size.width / _kCellSize).round());
    _gridRows = max(1, (size.height / _kCellSize).round());

    final imgW = size.width.ceil();
    final imgH = size.height.ceil();
    final fontSize = size.height * 0.85;

    // Render letter bitmap for coverage detection
    {
      final rec = ui.PictureRecorder();
      final canvas = Canvas(rec);
      final tp = TextPainter(
        text: TextSpan(
          text: letter,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.bold,
            fontFamily: _kTracingFont,
            color: Colors.black,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: size.width);
      tp.paint(
        canvas,
        Offset((size.width - tp.width) / 2, (size.height - tp.height) / 2),
      );
      final image = await rec.endRecording().toImage(imgW, imgH);
      if (_disposed) {
        image.dispose();
        return;
      }
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      if (_disposed || bytes == null) return;

      final cellW = size.width / _gridCols;
      final cellH = size.height / _gridRows;
      for (int col = 0; col < _gridCols; col++) {
        for (int row = 0; row < _gridRows; row++) {
          for (final xf in [0.3, 0.5, 0.7]) {
            for (final yf in [0.3, 0.5, 0.7]) {
              final px = ((col + xf) * cellW).round().clamp(0, imgW - 1);
              final py = ((row + yf) * cellH).round().clamp(0, imgH - 1);
              final idx = (py * imgW + px) * 4;
              if (idx + 3 < bytes.lengthInBytes &&
                  bytes.getUint8(idx + 3) > 40) {
                _letterCells.add(_cellId(col, row));
                break;
              }
            }
            if (_letterCells.contains(_cellId(col, row))) break;
          }
        }
      }
    }

    if (_disposed) return;

    // Build error cells buffer zone
    final Set<int> nearCells = {};
    final Set<int> farCells = {};
    const int innerRadiusSq = 25;
    const int outerRadiusSq = 64;
    const int maxRadius = 8;

    for (final cellId in _letterCells) {
      final col = cellId ~/ 10000;
      final row = cellId % 10000;
      for (int dc = -maxRadius; dc <= maxRadius; dc++) {
        for (int dr = -maxRadius; dr <= maxRadius; dr++) {
          final ncol = col + dc;
          final nrow = row + dr;
          if (ncol < 0 || ncol >= _gridCols || nrow < 0 || nrow >= _gridRows) {
            continue;
          }
          final distSq = dc * dc + dr * dr;
          final nid = _cellId(ncol, nrow);
          if (distSq < innerRadiusSq) {
            nearCells.add(nid);
          } else if (distSq <= outerRadiusSq) {
            farCells.add(nid);
          }
        }
      }
    }
    _errorCells.addAll(farCells.difference(nearCells));
    _initialized = true;
  }

  bool isPointNearLetter(Offset point) {
    if (!_initialized || _letterCells.isEmpty) return true;
    final cellW = _size.width / _gridCols;
    final cellH = _size.height / _gridRows;
    for (final cellId in _letterCells) {
      final col = cellId ~/ 10000;
      final row = cellId % 10000;
      final cx = (col + 0.5) * cellW;
      final cy = (row + 0.5) * cellH;
      if (sqrt(pow(cx - point.dx, 2) + pow(cy - point.dy, 2)) <=
          _kMaxDrawDistance) {
        return true;
      }
    }
    return false;
  }

  int _cellId(int col, int row) => col * 10000 + row;

  _SkeletonData buildSkeletonData({int scanStride = 2}) {
    if (!_initialized || _letterCells.isEmpty) {
      return _SkeletonData(checkpoints: [], errorCheckpoints: [], path: Path());
    }
    final cellW = _size.width / _gridCols;
    final cellH = _size.height / _gridRows;
    final hCenters = _collectHorizontalCenters(scanStride, cellW, cellH);
    final vCenters = _collectVerticalCenters(scanStride, cellW, cellH);
    final merged = _mergeClose(
      [...hCenters, ...vCenters],
      minDist: min(cellW, cellH) * 1.1,
    );
    final errorPts = _sampleErrorCheckpoints(cellW, cellH);
    return _SkeletonData(
      checkpoints: merged,
      errorCheckpoints: errorPts,
      path: Path(),
    );
  }

  List<Offset> _collectHorizontalCenters(
    int stride,
    double cellW,
    double cellH,
  ) {
    final centers = <Offset>[];
    for (int row = 0; row < _gridRows; row += stride) {
      int col = 0;
      while (col < _gridCols) {
        while (col < _gridCols && !_letterCells.contains(_cellId(col, row))) {
          col++;
        }
        if (col >= _gridCols) break;
        final runStart = col;
        while (col < _gridCols && _letterCells.contains(_cellId(col, row))) {
          col++;
        }
        final centerCol = (runStart + col - 1) / 2.0;
        centers.add(Offset((centerCol + 0.5) * cellW, (row + 0.5) * cellH));
      }
    }
    return centers;
  }

  List<Offset> _collectVerticalCenters(
    int stride,
    double cellW,
    double cellH,
  ) {
    final centers = <Offset>[];
    for (int col = 0; col < _gridCols; col += stride) {
      int row = 0;
      while (row < _gridRows) {
        while (row < _gridRows && !_letterCells.contains(_cellId(col, row))) {
          row++;
        }
        if (row >= _gridRows) break;
        final runStart = row;
        while (row < _gridRows && _letterCells.contains(_cellId(col, row))) {
          row++;
        }
        final centerRow = (runStart + row - 1) / 2.0;
        centers.add(Offset((col + 0.5) * cellW, (centerRow + 0.5) * cellH));
      }
    }
    return centers;
  }

  List<Offset> _mergeClose(List<Offset> points, {required double minDist}) {
    final sorted = [...points]..sort((a, b) {
      final dy = a.dy.compareTo(b.dy);
      return dy != 0 ? dy : a.dx.compareTo(b.dx);
    });
    final merged = <Offset>[];
    for (final p in sorted) {
      if (!merged.any((e) => (e - p).distance < minDist)) merged.add(p);
    }
    return merged;
  }

  List<Offset> _sampleErrorCheckpoints(double cellW, double cellH) {
    final pts = <Offset>[];
    final sorted = _errorCells.toList()..sort();
    for (int i = 0; i < sorted.length; i += 6) {
      final col = sorted[i] ~/ 10000;
      final row = sorted[i] % 10000;
      pts.add(Offset((col + 0.5) * cellW, (row + 0.5) * cellH));
    }
    return pts;
  }

  void dispose() => _disposed = true;
}

class _SkeletonData {
  const _SkeletonData({
    required this.checkpoints,
    required this.errorCheckpoints,
    required this.path,
  });
  final List<Offset> checkpoints;
  final List<Offset> errorCheckpoints;
  final Path path;
}

// =============================================================================
// Painters (same logic as look_listen_and_trace)
// =============================================================================

class _TracingPainter extends CustomPainter {
  const _TracingPainter({
    required this.letter,
    required this.strokes,
    required this.currentStroke,
    required this.isDone,
    this.hasError = false,
  });

  final String letter;
  final List<List<Offset>> strokes;
  final List<Offset> currentStroke;
  final bool isDone;
  final bool hasError;

  static const Color _dotColor = Color(0xFF4FC3F7);
  static const Color _traceColor = Color(0xFF2EABFB);
  static const Color _errorColor = Color(0xFFE53935);

  @override
  void paint(Canvas canvas, Size size) {
    final fontSize = size.height * 0.85;
    final color = isDone ? _traceColor : _dotColor;

    final tpOutline = TextPainter(
      text: TextSpan(
        text: letter,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
          fontFamily: _kTracingFont,
          foreground:
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 14.0
                ..strokeCap = StrokeCap.round
                ..strokeJoin = StrokeJoin.round
                ..color = color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: size.width);

    final tpFill = TextPainter(
      text: TextSpan(
        text: letter,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
          fontFamily: _kTracingFont,
          color: const Color(0xFFDAF1FF),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: size.width);

    final offsetX = (size.width - tpOutline.width) / 2;
    final offsetY = (size.height - tpOutline.height) / 2;

    tpOutline.paint(canvas, Offset(offsetX, offsetY));
    tpFill.paint(canvas, Offset((size.width - tpFill.width) / 2, (size.height - tpFill.height) / 2));

    final strokePaint =
        Paint()
          ..color =
              hasError
                  ? _errorColor
                  : (isDone ? _traceColor : _traceColor.withOpacity(0.85))
          ..strokeWidth = 28
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke;

    void drawStroke(List<Offset> pts) {
      if (pts.length < 2) return;
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (int i = 1; i < pts.length; i++) {
        path.lineTo(pts[i].dx, pts[i].dy);
      }
      canvas.drawPath(path, strokePaint);
    }

    for (final s in strokes) drawStroke(s);
    drawStroke(currentStroke);
  }

  @override
  bool shouldRepaint(covariant _TracingPainter old) =>
      old.isDone != isDone ||
      old.hasError != hasError ||
      old.currentStroke != currentStroke ||
      old.strokes != strokes;
}

// ─────────────────────────────────────────────────────────────────────────────
// SVG Tracing classes (same as look_listen_and_trace)
// ─────────────────────────────────────────────────────────────────────────────

class _SvgLetterDetector {
  final List<List<Offset>> checkpointsPerStroke;

  _SvgLetterDetector.fromPaths(List<Path> paths, {double spacing = 15.0})
      : checkpointsPerStroke = paths
            .map((p) => _samplePath(p, spacing))
            .toList();

  static List<Offset> _samplePath(Path path, double spacing) {
    final points = <Offset>[];
    for (final metric in path.computeMetrics()) {
      double dist = 0;
      while (dist < metric.length) {
        final tangent = metric.getTangentForOffset(dist);
        if (tangent != null) points.add(tangent.position);
        dist += spacing;
      }
      final end = metric.getTangentForOffset(metric.length);
      if (end != null &&
          (points.isEmpty || (points.last - end.position).distance > 1.0)) {
        points.add(end.position);
      }
    }
    if (points.isEmpty) points.add(path.getBounds().center);
    return points;
  }
}

class _SvgTracingPainter extends CustomPainter {
  const _SvgTracingPainter({
    required this.svgPaths,
    required this.strokes,
    required this.currentStroke,
    required this.currentStrokeIndex,
    required this.strokeCompleted,
    this.isDone = false,
    this.strokeTransitioning = false,
    this.blinkProgress,
    Listenable? repaint,
  }) : super(repaint: repaint);

  final List<Path> svgPaths;
  final List<List<Offset>> strokes;
  final List<Offset> currentStroke;
  final int currentStrokeIndex;
  final List<bool> strokeCompleted;
  final bool isDone;
  final bool strokeTransitioning;
  final double? blinkProgress;

  static const Color _fillColor = Color(0xFF80CAFF);
  static const Color _userTraceColor = Color(0xFF2EABFB);

  @override
  void paint(Canvas canvas, Size size) {
    // Track background
    for (int i = 0; i < svgPaths.length; i++) {
      final trackColor =
          i > currentStrokeIndex
              ? _fillColor.withValues(alpha: 0.3)
              : _fillColor;
      canvas.drawPath(
        svgPaths[i],
        Paint()
          ..color = trackColor
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 60.0,
      );
    }

    // Directional arrows
    if (currentStrokeIndex < svgPaths.length && !isDone && !strokeTransitioning) {
      _drawArrowsForPath(
        canvas,
        svgPaths[currentStrokeIndex],
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 3.5,
      );
    }

    // Completed strokes
    final perfectPaint =
        Paint()
          ..color = _userTraceColor
          ..strokeWidth = 60.0
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke;

    for (int i = 0; i < currentStrokeIndex; i++) {
      canvas.drawPath(svgPaths[i], perfectPaint);
    }

    // Active stroke mask
    if (currentStrokeIndex < svgPaths.length &&
        !strokeTransitioning &&
        (strokes.isNotEmpty || currentStroke.isNotEmpty)) {
      canvas.saveLayer(Offset.zero & size, Paint());
      canvas.drawPath(svgPaths[currentStrokeIndex], perfectPaint);
      canvas.saveLayer(
        Offset.zero & size,
        Paint()..blendMode = BlendMode.dstIn,
      );
      final maskPaint =
          Paint()
            ..color = const Color(0xFFFFFFFF)
            ..strokeWidth = 90.0
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..style = PaintingStyle.stroke;

      void drawMask(List<Offset> pts) {
        if (pts.isEmpty) return;
        if (pts.length == 1) {
          canvas.drawCircle(pts.first, 45.0, maskPaint);
          return;
        }
        final p = Path()..moveTo(pts.first.dx, pts.first.dy);
        for (int i = 1; i < pts.length; i++) {
          p.lineTo(pts[i].dx, pts[i].dy);
        }
        canvas.drawPath(p, maskPaint);
      }

      for (final s in strokes) drawMask(s);
      drawMask(currentStroke);
      canvas.restore();
      canvas.restore();
    }

    // Start circle
    if (currentStrokeIndex < svgPaths.length) {
      _drawStartCircle(canvas, svgPaths[currentStrokeIndex]);
    }
  }

  void _drawArrowsForPath(Canvas canvas, Path path, Paint paint) {
    for (final metric in path.computeMetrics()) {
      const double initialSkip = 38.0;
      final double remaining = metric.length - initialSkip - 15.0;
      if (remaining <= 0) continue;
      final int arrowCount = (remaining / 50.0).floor().clamp(2, 18);
      final double spacing = remaining / arrowCount;
      for (int i = 0; i < arrowCount; i++) {
        final double t = initialSkip + spacing * i + spacing * 0.5;
        final double arrowPos = i / (arrowCount > 1 ? arrowCount - 1 : 1);
        final double progress = blinkProgress ?? 0.0;
        double diff = (arrowPos - progress).abs();
        if (diff > 0.5) diff = 1.0 - diff;
        final double intensity = max(0.0, 1.0 - (diff * 4.0));
        final double alpha = 0.15 + 0.85 * intensity;
        final t1 = metric.getTangentForOffset(t);
        final t2 = metric.getTangentForOffset(min(metric.length, t + 2.0));
        if (t1 != null) {
          double angle = t1.angle;
          if (t2 != null) {
            angle = atan2(
              t2.position.dy - t1.position.dy,
              t2.position.dx - t1.position.dx,
            );
          }
          paint.color = Colors.white.withValues(alpha: alpha);
          _drawChevron(canvas, t1.position, angle, paint);
        }
      }
    }
  }

  void _drawChevron(Canvas canvas, Offset pos, double angle, Paint paint) {
    const double length = 8.0;
    const double width = 6.0;
    final dx = cos(angle);
    final dy = sin(angle);
    final nx = -dy;
    final ny = dx;
    final p1 = Offset(pos.dx - dx * length + nx * width, pos.dy - dy * length + ny * width);
    final p2 = Offset(pos.dx - dx * length - nx * width, pos.dy - dy * length - ny * width);
    canvas.drawPath(
      Path()
        ..moveTo(p1.dx, p1.dy)
        ..lineTo(pos.dx, pos.dy)
        ..lineTo(p2.dx, p2.dy),
      paint,
    );
  }

  void _drawStartCircle(Canvas canvas, Path path) {
    final metrics = path.computeMetrics().toList();
    if (metrics.isEmpty) return;
    final t1 = metrics.first.getTangentForOffset(0);
    final t2 = metrics.first.getTangentForOffset(2.0);
    if (t1 == null) return;
    double angle = t1.angle;
    if (t2 != null) {
      angle = atan2(
        t2.position.dy - t1.position.dy,
        t2.position.dx - t1.position.dx,
      );
    }
    canvas.drawCircle(
      t1.position,
      30.0,
      Paint()..color = const Color(0xFF4FC3F7),
    );
    _drawChevron(
      canvas,
      Offset(
        t1.position.dx + 2 * cos(angle),
        t1.position.dy + 2 * sin(angle),
      ),
      angle,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 4.5,
    );
  }

  @override
  bool shouldRepaint(covariant _SvgTracingPainter old) =>
      old.currentStroke != currentStroke ||
      old.strokes != strokes ||
      old.currentStrokeIndex != currentStrokeIndex ||
      old.strokeCompleted != strokeCompleted;
}

// ─────────────────────────────────────────────────────────────────────────────
// Extension helpers
// ─────────────────────────────────────────────────────────────────────────────

extension on SpeechResult {
  bool get isAnswered => this == SpeechResult.correct || this == SpeechResult.incorrect;
}
