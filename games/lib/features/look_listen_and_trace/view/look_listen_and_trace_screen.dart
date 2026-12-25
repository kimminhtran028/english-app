import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:audioplayers/audioplayers.dart';
import 'package:mingo_games/web/net_image.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:mingo_games/features/look_listen_and_trace/model/look_listen_and_trace_item.dart';
import 'package:mingo_games/features/look_listen_and_trace/mix/look_listen_and_trace_mix_adapter.dart';
import 'package:mingo_games/features/look_listen_and_trace/repository/look_listen_and_trace_repository.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/widgets/flamingo_overlay.dart';
import 'package:mingo_games/widgets/mixins/flamingo_mix_mode_mixin.dart';
import 'package:mingo_games/widgets/custom_close_button.dart';
import 'package:mingo_games/widgets/congrats_overlay.dart';
import 'package:mingo_games/features/look_listen_and_trace/data/alphabet_svg_paths.dart';
import 'package:mingo_games/features/look_listen_and_trace/utils/svg_path_parser.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Checkpoint completion threshold
// ─────────────────────────────────────────────────────────────────────────────
const double _kCheckpointCompletionThreshold = 1.0;

// Set to true to show checkpoint dots for debugging
const bool _kDebugCheckpoints = false;

// Grid cell size (logical pixels) for coverage detection
const double _kCellSize = 6.0;

// Maximum distance from letter to allow drawing (pixels)
const double _kMaxDrawDistance = 50.0;

enum _GameStep { fullWord, tracing, reveal }

const String _kTracingFont = 'UTM Avo';

// =============================================================================
// Main Screen
// =============================================================================

class LookListenAndTraceScreen extends StatefulWidget {
  const LookListenAndTraceScreen({
    super.key,
    this.hideAppBar = false,
    this.gameData,
    this.onComplete,
    this.isVisible = true,
    this.title,
  });

  final bool hideAppBar;
  final Map<String, dynamic>? gameData;
  final VoidCallback? onComplete;
  final bool isVisible;
  final String? title;

  @override
  State<LookListenAndTraceScreen> createState() =>
      _LookListenAndTraceScreenState();
}

class _LookListenAndTraceScreenState extends State<LookListenAndTraceScreen>
    with
        TickerProviderStateMixin,
        FlamingoMixModeMixin<LookListenAndTraceScreen> {
  final LookListenAndTraceRepository _repository =
      LookListenAndTraceRepository();
  final AudioPlayer _audioPlayer = AudioPlayer();
  final AudioPlayer _traceSoundPlayer = AudioPlayer();
  final AudioPlayer _correctSoundPlayer = AudioPlayer();

  List<LookListenAndTraceItem> _items = [];
  int _currentItemIndex = 0;
  _GameStep _currentStep = _GameStep.fullWord;
  int _currentLetterIndex = 0;

  bool _isLoading = true;
  String? _errorMessage;
  Timer? _stepTimer;
  bool _isCompleted = false;
  bool _isMixMode = false;
  bool _showCongratsOverlay = false;
  bool _isProcessingCongrats = false;

  // Tutorial video
  bool _showTutorialVideo = false;
  VideoPlayerController? _videoController;
  bool _videoInitialized = false;
  bool _isClosingVideo = false;
  late final AnimationController _videoCloseController;
  late final Animation<double> _videoCloseFade;
  late final Animation<double> _videoCloseScale;

  @override
  bool get isVisible => widget.isVisible;

  @override
  bool get isMixMode => _isMixMode;

  @override
  void initState() {
    super.initState();
    _isMixMode = widget.gameData != null;
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    _videoCloseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _videoCloseFade = Tween<double>(
      begin: 1.0,
      end: 0.0,
    ).chain(CurveTween(curve: Curves.easeIn)).animate(_videoCloseController);
    _videoCloseScale = Tween<double>(
      begin: 1.0,
      end: 0.85,
    ).chain(CurveTween(curve: Curves.easeIn)).animate(_videoCloseController);

    _loadItems();
  }

  @override
  void dispose() {
    _stepTimer?.cancel();
    _audioPlayer.dispose();
    _traceSoundPlayer.dispose();
    _correctSoundPlayer.dispose();
    _videoController?.dispose();
    _videoCloseController.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  void didUpdateWidget(LookListenAndTraceScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    handleVisibilityChange(oldWidget.isVisible, widget.isVisible);
    if (widget.isVisible && !oldWidget.isVisible && !_isCompleted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _isCompleted) return;
        if (!showFlamingo && _currentStep == _GameStep.fullWord) {
          _startFullWordStep();
        }
      });
    } else if (!widget.isVisible && oldWidget.isVisible) {
      _pauseGame();
    }
  }

  void _pauseGame() {
    _stepTimer?.cancel();
    _audioPlayer.stop();
    _traceSoundPlayer.stop();
    _correctSoundPlayer.stop();
    _videoController?.pause();
  }

  Future<void> _playTraceSound() async {
    try {
      await _traceSoundPlayer.stop();
      await _traceSoundPlayer.setVolume(1.0);
      await _traceSoundPlayer.play(AssetSource('sounds/trace-sound.mp4'));
    } catch (e) {
      debugPrint('[LLT] Trace sound error: $e');
    }
  }

  Future<void> _playCorrectSound() async {
    try {
      await _correctSoundPlayer.stop();
      await _correctSoundPlayer.play(AssetSource('sounds/correct.mp3'));
    } catch (e) {
      debugPrint('[LLT] Correct sound error: $e');
    }
  }

  @override
  void handleFlamingoAnimationComplete() {
    super.handleFlamingoAnimationComplete();
    if (!_isCompleted && widget.isVisible) {
      // Hiển thị video hướng dẫn trước, sau đó mới bắt đầu game
      _showTutorialVideoOverlay();
    }
  }

  Future<void> _showTutorialVideoOverlay() async {
    if (!mounted) return;
    _videoController = VideoPlayerController.asset(
      'assets/video/Change_to_video_full_pink.mp4',
    );
    try {
      await _videoController!.initialize();
      if (!mounted) {
        _videoController?.dispose();
        return;
      }
      setState(() {
        _videoInitialized = true;
        _showTutorialVideo = true;
      });
      _videoController!.play();
      // Chờ video kết thúc rồi bắt đầu game
      _videoController!.addListener(_onVideoEnd);
    } catch (e) {
      debugPrint('[LLT] Video error: $e');
      // Nếu video lỗi, bắt đầu game bình thường
      _startFullWordStep();
    }
  }

  void _onVideoEnd() {
    final ctrl = _videoController;
    if (ctrl == null || _isClosingVideo) return;
    if (ctrl.value.position >= ctrl.value.duration && !ctrl.value.isPlaying) {
      ctrl.removeListener(_onVideoEnd);
      Future.delayed(const Duration(seconds: 1), () {
        if (mounted) _runVideoCloseAnimation();
      });
    }
  }

  Future<void> _runVideoCloseAnimation() async {
    if (!mounted || _isClosingVideo) return;
    setState(() => _isClosingVideo = true);
    _videoCloseController.reset();
    await _videoCloseController.forward();
    if (!mounted) return;
    setState(() {
      _showTutorialVideo = false;
      _videoInitialized = false;
      _isClosingVideo = false;
    });
    _videoController?.dispose();
    _videoController = null;
    _startFullWordStep();
  }

  void _dismissTutorialVideo() {
    _videoController?.removeListener(_onVideoEnd);
    _runVideoCloseAnimation();
  }

  // ── Data Loading ─────────────────────────────────────────────────────────

  Future<void> _loadItems() async {
    if (widget.gameData != null) {
      _handleMixMode();
    } else {
      try {
        final items = await _repository.getItems();
        if (items.isEmpty) {
          setState(() {
            _errorMessage = 'No items available';
            _isLoading = false;
          });
          return;
        }
        _setupGameWithItems(items);
      } catch (e) {
        debugPrint('[LLT] Error: $e');
        setState(() {
          _errorMessage = 'Failed to load game data.';
          _isLoading = false;
        });
      }
    }
  }

  void _handleMixMode() {
    try {
      final adapter = LookListenAndTraceMixAdapter(gameData: widget.gameData);
      final items = adapter.parseItems();
      if (items.isEmpty) {
        setState(() {
          _errorMessage = 'No valid items found';
          _isLoading = false;
        });
        return;
      }
      _setupGameWithItems(items);
    } catch (e) {
      debugPrint('[LLT] Mix mode error: $e');
      setState(() {
        _errorMessage = 'Failed to load game data';
        _isLoading = false;
      });
    }
  }

  void _setupGameWithItems(List<LookListenAndTraceItem> items) {
    setState(() {
      _items = items;
      _currentItemIndex = 0;
      _currentStep = _GameStep.fullWord;
      _currentLetterIndex = _items[0].targetIndex ?? 0;
    });

    SchedulerBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await _preloadImages();
      if (!mounted) return;

      setState(() => _isLoading = false);
      markDataLoaded();

      if (!widget.isVisible) return;

      final shouldShowFlamingo =
          _isMixMode
              ? !hasShownFlamingo
              : (!hasShownFlamingo && _currentItemIndex == 0);

      if (shouldShowFlamingo) {
        checkAndShowFlamingoOnLoad(shouldShow: true);
      } else {
        _startFullWordStep();
      }
    });
  }

  Future<void> _preloadImages() async {
    if (_items.isEmpty || !mounted) return;
    final ctx = context;
    final tasks = <Future<void>>[];
    for (final item in _items) {
      if (item.image.isNotEmpty) {
        tasks.add(
          precacheImage(
            CachedNetworkImageProvider(item.image),
            ctx,
          ).catchError((_) => null),
        );
      }
    }
    await Future.wait(tasks);
  }

  // ── Step machine ──────────────────────────────────────────────────────────

  void _startFullWordStep() {
    _stepTimer?.cancel();
    if (!widget.isVisible || _isCompleted || !mounted) return;
    setState(() {
      _currentStep = _GameStep.fullWord;
      _currentLetterIndex = _items[_currentItemIndex].targetIndex ?? 0;
    });
    _playCurrentAudio();
    _stepTimer = Timer(const Duration(seconds: 2), _startTracingStep);
  }

  void _startTracingStep() {
    if (!mounted || _isCompleted) return;
    setState(() {
      _currentStep = _GameStep.tracing;
      // Tracing step maintains the same index
    });
  }

  /// Called by _TracingLetterWidget when a letter reaches ≥90% coverage
  void _onLetterPassed() {
    if (!mounted || _isCompleted) return;
    _traceSoundPlayer.stop();
    _playCorrectSound();
  }

  /// Called by _TracingLetterWidget after the delay to advance the game
  void _onLetterTraced() {
    if (!mounted || _isCompleted) return;

    // "data mới sẽ chỉ tô duy nhất 1 chữ trong từ"
    // All letters done (since we only trace one target letter) → show congrats animation
    setState(() {
      _currentStep = _GameStep.reveal;
      _showCongratsOverlay = true;
    });
    _stepTimer?.cancel();
  }

  void _advanceToNextItem() {
    if (!mounted || _isCompleted) return;
    final next = _currentItemIndex + 1;
    if (next >= _items.length) {
      _onGameComplete();
    } else {
      setState(() {
        _currentItemIndex = next;
        _currentLetterIndex = _items[next].targetIndex ?? 0;
      });
      _startFullWordStep();
    }
  }

  void _onCongratsComplete() async {
    if (!mounted || _isProcessingCongrats) return;
    setState(() => _isProcessingCongrats = true);

    setState(() => _showCongratsOverlay = false);

    // Chuyển sang item tiếp theo (hoặc kết thúc game nếu hết items)
    _advanceToNextItem();

    // Reset flag sau khi hoàn tất
    setState(() => _isProcessingCongrats = false);
  }

  Future<void> _playCurrentAudio() async {
    if (_items.isEmpty || _currentItemIndex >= _items.length) return;
    final audioUrl = _items[_currentItemIndex].audio;
    if (audioUrl.isNotEmpty) {
      try {
        await _audioPlayer.stop();
        await _audioPlayer.play(UrlSource(audioUrl));
      } catch (e) {
        debugPrint('[LLT] Audio error: $e');
      }
    }
  }

  void _onGameComplete() {
    if (_isCompleted) return;
    _pauseGame();
    if (_isMixMode && widget.onComplete != null) {
      setState(() => _isCompleted = true);
      widget.onComplete!();
    } else {
      if (mounted) {
        Navigator.of(
          context,
          rootNavigator: true,
        ).pushNamedAndRemoveUntil('/home', (r) => false);
      }
    }
  }

  void _onBackPressed() {
    _pauseGame();
    Navigator.of(
      context,
      rootNavigator: true,
    ).pushNamedAndRemoveUntil('/home', (r) => false);
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final scaler = ScreenScaler(context);

    Widget content;
    if (_isLoading) {
      content = _buildLoadingState(scaler);
    } else if (_errorMessage != null || _items.isEmpty) {
      content = _buildErrorState(scaler);
    } else {
      content = Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Column(
            children: [
              if (!widget.hideAppBar) _buildAppBar(scaler),
              Expanded(child: _buildGameContent(scaler)),
            ],
          ),
        ),
      );
    }

    return CongratsOverlay(
      show: _showCongratsOverlay,
      pronunciationAudioUrl:
          (_items.isNotEmpty && _currentItemIndex < _items.length)
              ? _items[_currentItemIndex].audio
              : null,
      onAnimationComplete: _onCongratsComplete,
      child: FlamingoOverlay(
        soundAssetPath: 'assets/sounds/look-listen-and-trace.mp3',
        show: showFlamingo,
        onAnimationComplete: handleFlamingoAnimationComplete,
        child: Stack(
          children: [
            content,
            // Video hướng dẫn overlay
            if (_showTutorialVideo && _videoInitialized)
              AnimatedBuilder(
                animation: _videoCloseController,
                builder: (context, child) {
                  return Opacity(
                    opacity: _videoCloseFade.value,
                    child: Transform.scale(
                      scale: _videoCloseScale.value,
                      child: child,
                    ),
                  );
                },
                child: GestureDetector(
                  onTap: _isClosingVideo ? null : _dismissTutorialVideo,
                  child: Container(
                    color: Colors.black87,
                    child: Stack(
                      children: [
                        Center(
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: ScreenScaler(context).w(16),
                            ),
                            child: AspectRatio(
                              aspectRatio: _videoController!.value.aspectRatio,
                              child: VideoPlayer(_videoController!),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 40,
                          right: 16,
                          child: GestureDetector(
                            onTap:
                                _isClosingVideo ? null : _dismissTutorialVideo,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.9),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.skip_next,
                                    size: 18,
                                    color: Colors.black87,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Skip',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.black87,
                                    ),
                                  ),
                                ],
                              ),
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
      ),
    );
  }

  Widget _buildAppBar(ScreenScaler scaler) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: scaler.w(16),
        vertical: scaler.h(12),
      ),
      child: Row(
        children: [
          CustomCloseButton(onPressed: _onBackPressed),
          Expanded(
            child: Text(
              widget.title ?? 'Look, Listen and Trace',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: scaler.f(20),
                fontWeight: FontWeight.w600,
                color: const Color(0xFF2EABFB),
              ),
            ),
          ),
          SizedBox(width: scaler.w(40)),
        ],
      ),
    );
  }

  Widget _buildGameContent(ScreenScaler scaler) {
    if (_items.isEmpty || _currentItemIndex >= _items.length) {
      return const SizedBox.shrink();
    }
    final item = _items[_currentItemIndex];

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
          switchInCurve: Curves.easeIn,
          switchOutCurve: Curves.easeOut,
          child: KeyedSubtree(
            key: ValueKey(
              '${_currentItemIndex}_${_currentStep.name}_$_currentLetterIndex',
            ),
            child: _buildStepContent(scaler, item),
          ),
        ),
      ),
    );
  }

  Widget _buildStepContent(ScreenScaler scaler, LookListenAndTraceItem item) {
    switch (_currentStep) {
      case _GameStep.fullWord:
        return _buildFullWordFrame(scaler, item);
      case _GameStep.tracing:
        return _buildTracingFrame(scaler, item);
      case _GameStep.reveal:
        return _buildRevealFrame(scaler, item);
    }
  }

  // ── Frame 1: Full dotted word + image ─────────────────────────────────────

  Widget _buildFullWordFrame(ScreenScaler scaler, LookListenAndTraceItem item) {
    return Column(
      children: [
        SizedBox(height: scaler.h(32)),
        Expanded(
          flex: 3, // Reduced further to give more space to image
          child: Center(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final word = item.text;
                double fontSize = 110;
                double letterSpacing = 8;

                if (word.length > 7) {
                  fontSize = 70;
                  letterSpacing = 4;
                } else if (word.length > 5) {
                  fontSize = 90;
                  letterSpacing = 6;
                }

                return FittedBox(
                  fit: BoxFit.scaleDown,
                  child: _DottedText(
                    text: word,
                    targetIndex: _currentLetterIndex,
                    fontSize: fontSize,
                    letterSpacing: letterSpacing,
                  ),
                );
              },
            ),
          ),
        ),
        Expanded(
          flex: 7, // Increased further
          child: Center(
            child: _buildImage(item.image, maxWidth: scaler.w(320)),
          ),
        ),
        SizedBox(height: scaler.h(24)),
      ],
    );
  }

  // ── Frame 2: Per-letter tracing + progress bar ────────────────────────────

  Widget _buildTracingFrame(ScreenScaler scaler, LookListenAndTraceItem item) {
    final word = item.text;
    final letter = word[_currentLetterIndex];

    return Column(
      children: [
        SizedBox(height: scaler.h(16)),
        // Progress bar
        _LetterProgressBar(word: word, currentIndex: _currentLetterIndex),
        SizedBox(height: scaler.h(8)),
        // Tracing canvas — key forces recreation when letter changes
        Expanded(
          flex: 6,
          child: _TracingLetterWidget(
            key: ValueKey('trace_${_currentItemIndex}_$_currentLetterIndex'),
            letter: letter,
            svgPaths: getSvgPathsFor(letter),
            onPass: _onLetterPassed,
            onComplete: _onLetterTraced,
            onTraceStart: _playTraceSound,
          ),
        ),
        // Image enlarged during tracing
        Expanded(
          flex: 4,
          child: Center(
            child: _buildImage(item.image, maxWidth: scaler.w(170)),
          ),
        ),
        SizedBox(height: scaler.h(16)),
      ],
    );
  }

  // ── Frame 3: Reveal ───────────────────────────────────────────────────────

  Widget _buildRevealFrame(ScreenScaler scaler, LookListenAndTraceItem item) {
    return Column(
      children: [
        SizedBox(height: scaler.h(32)),
        Expanded(
          flex: 3,
          child: Center(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final word = item.text;
                double fontSize = 120;
                double letterSpacing = 6;

                if (word.length > 7) {
                  fontSize = 80;
                  letterSpacing = 3;
                } else if (word.length > 5) {
                  fontSize = 100;
                  letterSpacing = 4;
                }

                return FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Stack(
                    children: [
                      // Lớp Outline để làm text trông dày hơn (bold)
                      Text(
                        word,
                        style: TextStyle(
                          fontSize: fontSize,
                          fontWeight: FontWeight.bold,
                          letterSpacing: letterSpacing,
                          fontFamily: _kTracingFont,
                          foreground:
                              Paint()
                                ..style = PaintingStyle.stroke
                                ..strokeWidth = 2.0
                                ..strokeJoin = StrokeJoin.round
                                ..color = const Color(0xFF2EABFB),
                        ),
                      ),
                      // Lớp Fill chính
                      Text(
                        word,
                        style: TextStyle(
                          fontSize: fontSize,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF2EABFB),
                          letterSpacing: letterSpacing,
                          fontFamily: _kTracingFont,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
        Expanded(
          flex: 7,
          child: Center(
            child: _buildImage(item.image, maxWidth: scaler.w(320)),
          ),
        ),
        SizedBox(height: scaler.h(24)),
      ],
    );
  }

  Widget _buildImage(String url, {double maxWidth = 160}) {
    if (url.isEmpty) return const SizedBox.shrink();
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxWidth),
      child: CachedNetworkImage(
        imageUrl: url,
        fit: BoxFit.contain,
        placeholder:
            (_, __) =>
                const Center(child: CircularProgressIndicator(strokeWidth: 2)),
        errorWidget:
            (_, __, ___) => Icon(
              Icons.image_not_supported_outlined,
              color: Colors.grey.shade400,
            ),
      ),
    );
  }

  Widget _buildLoadingState(ScreenScaler scaler) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(strokeWidth: scaler.w(3)),
            SizedBox(height: scaler.h(16)),
            Text(
              'Loading...',
              style: TextStyle(
                fontSize: scaler.f(16),
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(ScreenScaler scaler) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: scaler.w(32)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline,
                size: scaler.w(64),
                color: Colors.red.shade300,
              ),
              SizedBox(height: scaler.h(16)),
              Text(
                _errorMessage ?? 'An error occurred',
                style: TextStyle(
                  fontSize: scaler.f(16),
                  color: Colors.grey.shade700,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// _TracingLetterWidget — holds tracing state + coverage detector per letter
// =============================================================================

class _TracingLetterWidget extends StatefulWidget {
  const _TracingLetterWidget({
    super.key,
    required this.letter,
    this.svgPaths,
    required this.onComplete,
    this.onPass,
    this.onTraceStart,
  });

  final String letter;
  final List<String>? svgPaths;
  final VoidCallback onComplete;
  final VoidCallback? onPass;
  final VoidCallback? onTraceStart;

  @override
  State<_TracingLetterWidget> createState() => _TracingLetterWidgetState();
}

class _TracingLetterWidgetState extends State<_TracingLetterWidget>
    with TickerProviderStateMixin {
  final _detector = _LetterCoverageDetector();

  // SVG Logic
  _SvgLetterDetector? _svgDetector;
  final List<Path> _scaledPaths = [];
  int _currentStrokeIndex = 0;
  List<bool> _strokeCompleted = [];
  List<List<bool>> _visitedPerStroke = [];

  final List<List<Offset>> _strokes = [];
  List<Offset> _currentStroke = [];
  Timer? _completionTimer;

  // Checkpoint logic (Old)
  List<Offset> _checkpoints = [];
  List<bool> _visitedStatus = [];

  bool _isDone = false;
  bool _detectorReady = false;

  // Error detection
  List<Offset> _errorCheckpoints = [];
  List<bool> _errorVisitedStatus = [];
  static const double _kErrorResetThreshold =
      0.25; // 25% error coverage triggers reset

  bool _hasError = false;
  bool _strokeTransitioning = false; // New flag for stroke delay activity
  late AnimationController _shakeController;
  late Animation<double> _shakeAnimation;
  late AnimationController _arrowBlinkController;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _shakeAnimation = Tween<double>(
      begin: 0.0,
      end: 4.0 * pi,
    ).animate(CurvedAnimation(parent: _shakeController, curve: Curves.linear));
    _arrowBlinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _shakeController.dispose();
    _arrowBlinkController.dispose();
    _completionTimer?.cancel();
    _detector.dispose();
    super.dispose();
  }

  void _initDetector(Size size) {
    if (_detectorReady) return;
    _detectorReady = true;

    if (widget.svgPaths != null) {
      _scaledPaths.clear();

      // Keep aspect ratio & center the 100x100 logical viewbox within the given constraints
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
            jitter: 4.5, // Tăng độ lệch ngẫu nhiên để thấy rõ hiệu ứng viết tay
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
      _syncCheckpointsFromDetector();
      setState(() {});
    });
  }

  void _syncCheckpointsFromDetector() {
    final skeletonData = _detector.buildSkeletonData();
    _checkpoints = skeletonData.checkpoints;
    _visitedStatus = List<bool>.filled(_checkpoints.length, false);

    _errorCheckpoints = skeletonData.errorCheckpoints;
    _errorVisitedStatus = List<bool>.filled(_errorCheckpoints.length, false);
  }

  void _markVisitedCheckpoints(Offset point) {
    final scaler = ScreenScaler(context);
    final visitDistance = scaler.s(35);
    bool hasChanges = false;

    if (widget.svgPaths != null) {
      if (_currentStrokeIndex >= _visitedPerStroke.length) return;
      final pts = _svgDetector!.checkpointsPerStroke[_currentStrokeIndex];
      final visited = _visitedPerStroke[_currentStrokeIndex];

      int targetIndex = -1;
      for (int i = 0; i < visited.length; i++) {
        if (!visited[i]) {
          targetIndex = i;
          break;
        }
      }

      if (targetIndex != -1) {
        // Allow connecting points ahead with tighter distance to prevent jitter
        for (int i = targetIndex; i < min(pts.length, targetIndex + 5); i++) {
          if ((pts[i] - point).distance < visitDistance * 1.2) {
            for (int j = targetIndex; j <= i; j++) visited[j] = true;
            hasChanges = true;
            break;
          }
        }
      }
      if (hasChanges && mounted) setState(() {});
      return;
    }

    if (_checkpoints.isEmpty || _visitedStatus.isEmpty) return;

    for (int i = 0; i < _checkpoints.length; i++) {
      if (_visitedStatus[i]) continue;
      if ((point - _checkpoints[i]).distance < visitDistance) {
        _visitedStatus[i] = true;
        hasChanges = true;
      }
    }

    // Check error points
    for (int i = 0; i < _errorCheckpoints.length; i++) {
      if (_errorVisitedStatus[i]) continue;
      if ((point - _errorCheckpoints[i]).distance < visitDistance * 0.8) {
        _errorVisitedStatus[i] = true;
        hasChanges = true;
      }
    }

    if (hasChanges && mounted) {
      setState(() {});
    }
  }

  void _onPanStart(DragStartDetails d) {
    if (_isDone || _hasError || _strokeTransitioning) return;

    bool isNearStartCircle = false;
    if (widget.svgPaths != null) {
      final pts = _svgDetector!.checkpointsPerStroke[_currentStrokeIndex];
      if (pts.isNotEmpty) {
        isNearStartCircle = (d.localPosition - pts[0]).distance <= 60.0;
      }
    } else {
      isNearStartCircle = _detector.isPointNearLetter(d.localPosition);
    }

    if (!isNearStartCircle) return;

    setState(() {
      _currentStroke = [d.localPosition];
    });
    widget.onTraceStart?.call();
    _completionTimer?.cancel();
    _completionTimer = null;

    _markVisitedCheckpoints(d.localPosition);
    _refreshCompletion();
  }

  void _onPanUpdate(DragUpdateDetails d) {
    if (_isDone || _hasError) return; // Prevent drawing if error is showing

    bool isNear = false;
    if (widget.svgPaths != null) {
      // Only allow moving forward relative to the LAST visited checkpoint
      final pts = _svgDetector!.checkpointsPerStroke[_currentStrokeIndex];
      final visited = _visitedPerStroke[_currentStrokeIndex];
      int targetIndex = visited.indexWhere((e) => !e);
      if (targetIndex == -1) targetIndex = visited.length - 1;

      if (pts.isNotEmpty) {
        isNear = (d.localPosition - pts[targetIndex]).distance <= 80.0;
      }
    } else {
      isNear = _detector.isPointNearLetter(d.localPosition);
    }

    if (!isNear) return;

    setState(() {
      _currentStroke.add(d.localPosition);
    });
    _markVisitedCheckpoints(d.localPosition);
    _refreshCompletion();
  }

  void _onPanEnd(DragEndDetails d) {
    if (_hasError) return; // Only prevent if error is showing
    setState(() {
      if (widget.svgPaths != null) {
        if (!_isDone && _currentStrokeIndex < _visitedPerStroke.length) {
          final visited = _visitedPerStroke[_currentStrokeIndex];
          final percent =
              visited.isEmpty
                  ? 0.0
                  : visited.where((e) => e).length / visited.length;
          if (percent < _kCheckpointCompletionThreshold) {
            // Reset active progress if lifted before absolute completion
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

    // Nếu đã đủ 100%, bắt đầu chờ 2s trước khi kết thúc
    if (_isDone) {
      _completionTimer?.cancel();
      _completionTimer = Timer(const Duration(seconds: 2), () {
        if (mounted) widget.onComplete();
      });
    }
  }

  void _refreshCompletion() {
    setState(() {});

    if (widget.svgPaths != null) {
      if (_currentStrokeIndex >= _strokeCompleted.length) return;

      final visited = _visitedPerStroke[_currentStrokeIndex];
      final percent =
          visited.isEmpty
              ? 0.0
              : visited.where((e) => e).length / visited.length;

      if (percent >= _kCheckpointCompletionThreshold) {
        _strokeCompleted[_currentStrokeIndex] = true;
        _currentStroke.clear();
        _strokes.clear();

        _currentStrokeIndex++;

        if (_currentStrokeIndex < _scaledPaths.length) {
          // Delay before enabling the next stroke
          _strokeTransitioning = true;
          Future.delayed(const Duration(milliseconds: 500), () {
            if (mounted) setState(() => _strokeTransitioning = false);
          });
        }

        if (_currentStrokeIndex >= _scaledPaths.length && !_isDone) {
          setState(() => _isDone = true);
          widget.onPass?.call();
        }
      }
      return;
    }

    // Check error first (Old logic)
    if (_errorCheckpoints.isNotEmpty && !_hasError) {
      final errorPercent =
          _errorVisitedStatus.where((e) => e).length / _errorCheckpoints.length;
      if (errorPercent >= _kErrorResetThreshold) {
        _triggerErrorAndReset();
        return;
      }
    }

    if (_hasError) return;

    final percent =
        _checkpoints.isEmpty
            ? 0
            : (_visitedStatus.where((e) => e).length / _visitedStatus.length);
    if (percent >= _kCheckpointCompletionThreshold && !_isDone) {
      setState(() => _isDone = true);
      widget.onPass?.call();
    }
  }

  void _triggerErrorAndReset() async {
    if (!mounted) return;
    setState(() {
      _hasError = true;
    });
    // Optional: play a "mistake" sound here if available
    _shakeController.forward(from: 0.0);

    // Delay slightly to let the user see the red stroke and shake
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

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        _initDetector(size);
        final content = AnimatedBuilder(
          animation: _arrowBlinkController,
          builder: (context, _) {
            return Stack(
              children: [
                GestureDetector(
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
                              debugCheckpoints:
                                  _kDebugCheckpoints
                                      ? _svgDetector?.checkpointsPerStroke ?? []
                                      : const [],
                              debugVisited:
                                  _kDebugCheckpoints
                                      ? _visitedPerStroke
                                      : const [],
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
                              debugCheckpoints:
                                  _kDebugCheckpoints ? _checkpoints : const [],
                              debugVisited:
                                  _kDebugCheckpoints
                                      ? _visitedStatus
                                      : const [],
                              debugErrorCheckpoints: _errorCheckpoints,
                              debugErrorVisited: _errorVisitedStatus,
                            ),
                            size: Size.infinite,
                          ),
                ),
                if (_isDone) const SizedBox.shrink(),
              ],
            );
          },
        );

        // Apply shake animation when error happens
        return AnimatedBuilder(
          animation: _shakeAnimation,
          builder: (context, child) {
            // Using sin() to generate shaking offset (-6.0 to 6.0)
            final offset = sin(_shakeAnimation.value) * 6.0;
            return Transform.translate(offset: Offset(offset, 0), child: child);
          },
          child: content,
        );
      },
    );
  }
}

// =============================================================================
// _LetterCoverageDetector — pixel-grid based coverage computation
// =============================================================================

class _LetterCoverageDetector {
  /// Grid cells that belong to the letter (pre-computed from bitmap)
  final Set<int> _letterCells = {};

  /// Cells surrounding the letter that trigger errors if traced too much
  final Set<int> _errorCells = {};

  bool _initialized = false;
  bool _disposed = false;

  int _gridCols = 0;
  int _gridRows = 0;
  Size _size = Size.zero;

  Set<int> get letterCells => _letterCells;
  int get gridCols => _gridCols;
  int get gridRows => _gridRows;

  /// Initialise: render letter to bitmap, find which cells have letter pixels.
  Future<void> initialize({required String letter, required Size size}) async {
    if (_initialized || _disposed || size == Size.zero) return;
    _size = size;
    _gridCols = max(1, (size.width / _kCellSize).round());
    _gridRows = max(1, (size.height / _kCellSize).round());

    final imgW = size.width.ceil();
    final imgH = size.height.ceil();
    final fontSize = size.height * 0.85; // Cỡ chữ siêu lớn

    // ── Render 1: FILLED — for coverage detection ──────────────────────────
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

    // ── Generate Error Cells: a "buffer zone" around the letter ─────────────
    if (_disposed) return;

    final Set<int> nearCells = {};
    final Set<int> farCells = {};
    const int innerRadiusSq = 25; // 5^2 distance (safe zone distance)
    const int outerRadiusSq = 64; // 8^2 distance (error points band)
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

    // Tìm cell gần nhất có chữ cái
    double minDist = double.infinity;

    for (final cellId in _letterCells) {
      final col = cellId ~/ 10000;
      final row = cellId % 10000;
      final cx = (col + 0.5) * cellW;
      final cy = (row + 0.5) * cellH;
      final dist = sqrt(pow(cx - point.dx, 2) + pow(cy - point.dy, 2));
      if (dist < minDist) minDist = dist;
      if (minDist <= _kMaxDrawDistance) return true;
    }

    return minDist <= _kMaxDrawDistance;
  }

  int _cellId(int col, int row) => col * 10000 + row;

  _SkeletonData buildSkeletonData({int scanStride = 2}) {
    if (!_initialized || _letterCells.isEmpty) {
      return _SkeletonData(
        checkpoints: const [],
        errorCheckpoints: const [],
        path: Path(),
      );
    }

    final cellW = _size.width / _gridCols;
    final cellH = _size.height / _gridRows;
    final horizontalCenters = _collectHorizontalCenters(scanStride);
    final verticalCenters = _collectVerticalCenters(scanStride);
    final mergedCheckpoints = _mergeCloseCheckpoints([
      ...horizontalCenters,
      ...verticalCenters,
    ], minDistance: min(cellW, cellH) * 1.1);

    // Build error checkpoints from _errorCells (sampled)
    final errorCheckpoints = _sampleErrorCheckpoints(cellW, cellH);

    final skeletonPath =
        Path()
          ..addPath(
            _buildHorizontalSkeletonPath(horizontalCenters, cellH),
            Offset.zero,
          )
          ..addPath(
            _buildVerticalSkeletonPath(verticalCenters, cellW),
            Offset.zero,
          );

    return _SkeletonData(
      checkpoints: mergedCheckpoints,
      errorCheckpoints: errorCheckpoints,
      path: skeletonPath,
    );
  }

  List<Offset> _sampleErrorCheckpoints(double cellW, double cellH) {
    final List<Offset> points = [];
    final List<int> sortedCells = _errorCells.toList()..sort();

    // Sampling every N cells to avoid thousands of points
    const int step = 6;
    for (int i = 0; i < sortedCells.length; i += step) {
      final cellId = sortedCells[i];
      final col = cellId ~/ 10000;
      final row = cellId % 10000;
      points.add(Offset((col + 0.5) * cellW, (row + 0.5) * cellH));
    }
    return points;
  }

  List<Offset> _collectHorizontalCenters(int scanStride) {
    final cellW = _size.width / _gridCols;
    final cellH = _size.height / _gridRows;
    final centers = <Offset>[];

    for (int row = 0; row < _gridRows; row += scanStride) {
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
        final runEnd = col - 1;
        final centerCol = (runStart + runEnd) / 2;
        centers.add(Offset((centerCol + 0.5) * cellW, (row + 0.5) * cellH));
      }
    }

    return centers;
  }

  List<Offset> _collectVerticalCenters(int scanStride) {
    final cellW = _size.width / _gridCols;
    final cellH = _size.height / _gridRows;
    final centers = <Offset>[];

    for (int col = 0; col < _gridCols; col += scanStride) {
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
        final runEnd = row - 1;
        final centerRow = (runStart + runEnd) / 2;
        centers.add(Offset((col + 0.5) * cellW, (centerRow + 0.5) * cellH));
      }
    }

    return centers;
  }

  List<Offset> _mergeCloseCheckpoints(
    List<Offset> points, {
    required double minDistance,
  }) {
    final sorted = [...points]..sort((a, b) {
      final dy = a.dy.compareTo(b.dy);
      if (dy != 0) return dy;
      return a.dx.compareTo(b.dx);
    });

    final merged = <Offset>[];
    for (final point in sorted) {
      final hasNearbyPoint = merged.any(
        (existing) => (existing - point).distance < minDistance,
      );
      if (!hasNearbyPoint) {
        merged.add(point);
      }
    }

    return merged;
  }

  Path _buildHorizontalSkeletonPath(List<Offset> centers, double cellH) {
    final path = Path();
    final halfHeight = cellH * 0.5;

    for (final center in centers) {
      path.moveTo(center.dx, center.dy - halfHeight);
      path.lineTo(center.dx, center.dy + halfHeight);
    }

    return path;
  }

  Path _buildVerticalSkeletonPath(List<Offset> centers, double cellW) {
    final path = Path();
    final halfWidth = cellW * 0.5;

    for (final center in centers) {
      path.moveTo(center.dx - halfWidth, center.dy);
      path.lineTo(center.dx + halfWidth, center.dy);
    }

    return path;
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
// _TracingPainter
// =============================================================================

class _TracingPainter extends CustomPainter {
  const _TracingPainter({
    required this.letter,
    required this.strokes,
    required this.currentStroke,
    required this.isDone,
    this.hasError = false,
    this.debugCheckpoints = const [],
    this.debugVisited = const [],
    this.debugErrorCheckpoints = const [],
    this.debugErrorVisited = const [],
  });

  final String letter;
  final List<List<Offset>> strokes;
  final List<Offset> currentStroke;
  final bool isDone;
  final bool hasError;
  final List<Offset> debugCheckpoints;
  final List<bool> debugVisited;
  final List<Offset> debugErrorCheckpoints;
  final List<bool> debugErrorVisited;

  static const Color _dotColor = Color(0xFF4FC3F7);
  static const Color _traceColor = Color(0xFF2EABFB);
  static const Color _doneColor = Color(0xFF2EABFB);
  static const Color _errorColor = Color(0xFFE53935); // Red color for error

  @override
  void paint(Canvas canvas, Size size) {
    final fontSize = size.height * 0.85; // Tăng cỡ chữ lên
    final color = isDone ? _doneColor : _dotColor;

    // ── 1. Layer Outline siêu dày (nằm dưới cùng) ──────────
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
                ..strokeWidth =
                    14.0 // Béo nhất để tạo viền đủ to sau khi bị lấp
                ..strokeCap = StrokeCap.round
                ..strokeJoin = StrokeJoin.round
                ..color = color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: size.width);

    // ── 2. Layer Fill (màu nền, nằm giữa đè lên Outline, che dấu vết cuộn)
    final tpFill = TextPainter(
      text: TextSpan(
        text: letter,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
          fontFamily: _kTracingFont,
          color: const Color(0xFFDAF1FF), // MÀU NỀN CỰC KỲ QUAN TRỌNG
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: size.width);

    final offsetOutline = Offset(
      (size.width - tpOutline.width) / 2,
      (size.height - tpOutline.height) / 2,
    );
    final offsetFill = Offset(
      (size.width - tpFill.width) / 2,
      (size.height - tpFill.height) / 2,
    );

    // Vẽ theo thứ tự: Outline dưới, Fill trên
    tpOutline.paint(canvas, offsetOutline);
    tpFill.paint(canvas, offsetFill);

    // ── 3. User's drawn strokes (nằm trên cùng) ─────────────────────────
    final strokePaint =
        Paint()
          ..color =
              hasError
                  ? _errorColor
                  : (isDone ? _doneColor : _traceColor.withOpacity(0.85))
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

    for (final stroke in strokes) drawStroke(stroke);
    drawStroke(currentStroke);

    // ── 3. Debug: checkpoint dots ──────────────────────────────────────────
    if (_kDebugCheckpoints && debugCheckpoints.isNotEmpty) {
      for (int i = 0; i < debugCheckpoints.length; i++) {
        final visited = i < debugVisited.length && debugVisited[i];
        canvas.drawCircle(
          debugCheckpoints[i],
          5,
          Paint()..color = visited ? Colors.green : Colors.red,
        );
      }
    }

    // ── 4. Debug: Error points ─────
    if (_kDebugCheckpoints && debugErrorCheckpoints.isNotEmpty) {
      final List<Offset> redPoints = [];
      final List<Offset> orangePoints = [];
      for (int i = 0; i < debugErrorCheckpoints.length; i++) {
        final visited = i < debugErrorVisited.length && debugErrorVisited[i];
        if (visited) {
          orangePoints.add(debugErrorCheckpoints[i]);
        } else {
          redPoints.add(debugErrorCheckpoints[i]);
        }
      }
      if (redPoints.isNotEmpty) {
        canvas.drawPoints(
          ui.PointMode.points,
          redPoints,
          Paint()
            ..color = Colors.red.withOpacity(0.5)
            ..strokeWidth = 5.0
            ..strokeCap = StrokeCap.round,
        );
      }
      if (orangePoints.isNotEmpty) {
        canvas.drawPoints(
          ui.PointMode.points,
          orangePoints,
          Paint()
            ..color = Colors.orange.withOpacity(0.5)
            ..strokeWidth = 5.0
            ..strokeCap = StrokeCap.round,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TracingPainter old) =>
      old.isDone != isDone ||
      old.hasError != hasError ||
      old.currentStroke != currentStroke ||
      old.strokes != strokes ||
      old.debugVisited != debugVisited;
}

// =============================================================================
// _DottedText (Frame 1 — full word)
// =============================================================================

class _LetterProgressBar extends StatelessWidget {
  const _LetterProgressBar({required this.word, required this.currentIndex});

  final String word;
  final int currentIndex;

  @override
  Widget build(BuildContext context) {
    final scaler = ScreenScaler(context);
    const doneFill = Color(0xFF2EABFB);
    const currentColor = Color(0xFF2EABFB);
    const pendingColor = Color(0xFFB0D8F0);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(word.length, (i) {
            final isCurrent = i == currentIndex;
            // In single letter trace mode, all letters except the current one are "pre-filled"
            final isDone = i != currentIndex;
            final color = isDone || isCurrent ? currentColor : pendingColor;

            return AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              margin: const EdgeInsets.symmetric(horizontal: 5),
              width: isCurrent ? 44 : 36, // Increased from 38 : 28
              height: isCurrent ? 44 : 36, // Increased from 38 : 28
              decoration: BoxDecoration(
                color: isDone ? doneFill : Colors.transparent,
                borderRadius: BorderRadius.circular(10), // Increased slightly
                border: Border.all(color: color, width: 2.5),
              ),
              child: Center(
                child: Text(
                  word[i],
                  style: TextStyle(
                    fontSize: isCurrent ? 24 : 18, // Increased from 19 : 13
                    fontWeight: FontWeight.bold,
                    color: isDone ? Colors.white : color,
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

// =============================================================================
// _DottedText (Frame 1 — full word)
// =============================================================================

class _DottedText extends StatelessWidget {
  const _DottedText({
    required this.text,
    this.targetIndex,
    this.fontSize = 80,
    this.letterSpacing = 0,
  });

  final String text;
  final int? targetIndex;
  final double fontSize;
  final double letterSpacing;

  @override
  Widget build(BuildContext context) {
    final List<TextSpan> outlineSpans = [];
    final List<TextSpan> fillSpans = [];

    for (int i = 0; i < text.length; i++) {
      final isTarget = targetIndex == null || i == targetIndex;

      final outlineColor = const Color(0xFF2EABFB);
      final fillColor = isTarget ? Colors.transparent : const Color(0xFF2EABFB);

      outlineSpans.add(
        TextSpan(
          text: text[i],
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w500, // Medium weight for cleaner look
            letterSpacing: letterSpacing,
            fontFamily: _kTracingFont,
            foreground:
                Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = 3.0
                  ..strokeJoin = StrokeJoin.round
                  ..color = outlineColor,
          ),
        ),
      );

      fillSpans.add(
        TextSpan(
          text: text[i],
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w500,
            letterSpacing: letterSpacing,
            fontFamily: _kTracingFont,
            color: fillColor,
          ),
        ),
      );
    }

    // Stack thứ tự: Outline xuống dưới, sau đó Fill đè lên trên lấp lõi!
    return Stack(
      children: [
        RichText(text: TextSpan(children: outlineSpans)),
        RichText(text: TextSpan(children: fillSpans)),
      ],
    );
  }
}

// =============================================================================
// SVG Tracing Implementation
// =============================================================================

class _SvgLetterDetector {
  final List<List<Offset>> checkpointsPerStroke;

  _SvgLetterDetector.fromPaths(List<Path> paths, {double spacing = 15.0})
    : checkpointsPerStroke = paths.map((p) => _samplePath(p, spacing)).toList();

  static List<Offset> _samplePath(Path path, double spacing) {
    final points = <Offset>[];
    for (final metric in path.computeMetrics()) {
      double dist = 0;
      while (dist < metric.length) {
        final tangent = metric.getTangentForOffset(dist);
        if (tangent != null) points.add(tangent.position);
        dist += spacing;
      }
      final endTangent = metric.getTangentForOffset(metric.length);
      if (endTangent != null) {
        if (points.isEmpty ||
            (points.last - endTangent.position).distance > 1.0) {
          points.add(endTangent.position);
        }
      }
    }
    if (points.isEmpty) {
      final bounds = path.getBounds();
      points.add(bounds.center);
    }
    return points;
  }

  bool isPointNearStroke(int strokeIndex, Offset point, double threshold) {
    if (strokeIndex >= checkpointsPerStroke.length) return false;
    final points = checkpointsPerStroke[strokeIndex];
    for (final pt in points) {
      if ((pt - point).distance < threshold) return true;
    }
    return false;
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
    this.debugCheckpoints = const [],
    this.debugVisited = const [],
    this.blinkProgress,
    Listenable? repaint,
  }) : super(repaint: repaint);

  final List<Path> svgPaths;
  final List<List<Offset>> strokes; // User drawn
  final List<Offset> currentStroke;
  final int currentStrokeIndex;
  final List<bool> strokeCompleted;
  final bool strokeTransitioning;
  final bool isDone;

  final List<List<Offset>> debugCheckpoints;
  final List<List<bool>> debugVisited;
  final double? blinkProgress;

  static const Color _fillColor = Color(
    0xFF80CAFF,
  ); // Đậm hơn một chút theo yêu cầu
  static const Color _userTraceColor = Color(0xFF2EABFB);

  @override
  void paint(Canvas canvas, Size size) {
    // Layer 2: Inner fill (solid track)
    for (int i = 0; i < svgPaths.length; i++) {
      final isFuture = i > currentStrokeIndex;
      final trackColor =
          isFuture ? _fillColor.withValues(alpha: 0.3) : _fillColor;

      final innerFillPaint =
          Paint()
            ..color = trackColor
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = 60.0; // Tăng độ dày nét vẽ (béo hơn)

      canvas.drawPath(svgPaths[i], innerFillPaint);
    }

    // Layer 3: Directional arrows — only for the CURRENT active stroke
    if (currentStrokeIndex < svgPaths.length &&
        !isDone &&
        !strokeTransitioning) {
      final arrowPaint =
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = 3.5;

      _drawArrowsForPath(canvas, svgPaths[currentStrokeIndex], arrowPaint);
    }

    // Completed SVG Paths (Drawn permanently)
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

    // Active SVG Path (Masked to exactly where user traced)
    if (currentStrokeIndex < svgPaths.length &&
        !strokeTransitioning &&
        (strokes.isNotEmpty || currentStroke.isNotEmpty)) {
      // 1. Group the masked operation in its own layer
      canvas.saveLayer(Offset.zero & size, Paint());

      // 2. Draw the target path (xanh dương)
      canvas.drawPath(svgPaths[currentStrokeIndex], perfectPaint);

      // 3. Apply the mask using nested layer with dstIn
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

      canvas.restore(); // Restore mask layer (applies dstIn)
      canvas.restore(); // Restore main group layer
    }

    // Layer 5: Start circle — only for the CURRENT active stroke (Drawn ON TOP of everything)
    if (currentStrokeIndex < svgPaths.length) {
      _drawStartCircle(canvas, svgPaths[currentStrokeIndex]);
    }

    // Debug Checkpoints
    if (_kDebugCheckpoints && debugCheckpoints.isNotEmpty) {
      for (int i = 0; i < debugCheckpoints.length; i++) {
        final pts = debugCheckpoints[i];
        final visited = i < debugVisited.length ? debugVisited[i] : [];
        for (int j = 0; j < pts.length; j++) {
          final isVisited = j < visited.length && visited[j];
          canvas.drawCircle(
            pts[j],
            4,
            Paint()..color = isVisited ? Colors.green : Colors.red,
          );
        }
      }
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

        // Loop effect: The blink "center" moves from 0 to 1 over the duration
        final double arrowPos = i / (arrowCount > 1 ? arrowCount - 1 : 1);
        final double progress = blinkProgress ?? 0.0;

        // Circular distance for infinite loop
        double diff = (arrowPos - progress).abs();
        if (diff > 0.5) diff = 1.0 - diff;

        // Sharp falloff creates a moving bright spot
        final double intensity = max(0.0, 1.0 - (diff * 4.0));
        final double alpha = 0.15 + 0.85 * intensity;

        final tangent1 = metric.getTangentForOffset(t);
        final tangent2 = metric.getTangentForOffset(
          min(metric.length, t + 2.0),
        );

        if (tangent1 != null) {
          final p1 = tangent1.position;
          double angle = tangent1.angle;
          if (tangent2 != null) {
            angle = atan2(
              tangent2.position.dy - p1.dy,
              tangent2.position.dx - p1.dx,
            );
          }

          paint.color = Colors.white.withValues(alpha: alpha);
          _drawChevron(canvas, p1, angle, paint);
        }
      }
    }
  }

  void _drawChevron(Canvas canvas, Offset position, double angle, Paint paint) {
    const double length = 8.0;
    const double width = 6.0;

    final dx = cos(angle);
    final dy = sin(angle);
    final nx = -dy;
    final ny = dx;

    final p1 = Offset(
      position.dx - dx * length + nx * width,
      position.dy - dy * length + ny * width,
    );
    final p2 = Offset(
      position.dx - dx * length - nx * width,
      position.dy - dy * length - ny * width,
    );

    final path =
        Path()
          ..moveTo(p1.dx, p1.dy)
          ..lineTo(position.dx, position.dy)
          ..lineTo(p2.dx, p2.dy);

    canvas.drawPath(path, paint);
  }

  void _drawStartCircle(Canvas canvas, Path path) {
    final metrics = path.computeMetrics().toList();
    if (metrics.isEmpty) return;
    final tangent1 = metrics.first.getTangentForOffset(0);
    final tangent2 = metrics.first.getTangentForOffset(2.0);
    if (tangent1 == null) return;

    double trueAngle = tangent1.angle;
    if (tangent2 != null) {
      trueAngle = atan2(
        tangent2.position.dy - tangent1.position.dy,
        tangent2.position.dx - tangent1.position.dx,
      );
    }

    final position = tangent1.position;
    // Điểm đặt nét: Viền mỏng hơn và màu xanh nhạt hơn
    const double rOuter = 30.0; // Half of 60.0 stroke width for perfect fit
    const Color _startCircleBorderColor = Color(
      0xFF4FC3F7,
    ); // Màu xanh thay vì tím

    // Circle: Fully filled with blue
    canvas.drawCircle(
      position,
      rOuter,
      Paint()..color = _startCircleBorderColor,
    );

    // Arrow inside (white)
    _drawChevron(
      canvas,
      Offset(
        position.dx + 2 * cos(trueAngle),
        position.dy + 2 * sin(trueAngle),
      ),
      trueAngle,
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
      old.strokeCompleted != strokeCompleted ||
      old.debugVisited != debugVisited;
}
