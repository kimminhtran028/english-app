import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:mingo_games/features/listen_and_circle/bloc/listen_and_circle_bloc.dart';
import 'package:mingo_games/features/listen_and_circle/bloc/listen_and_circle_event.dart';
import 'package:mingo_games/features/listen_and_circle/bloc/listen_and_circle_state.dart';
import 'package:mingo_games/features/listen_and_circle/model/listen_and_circle_model.dart';
import 'package:mingo_games/features/mix_mode/models/mix_mode_score_result.dart';
import 'package:mingo_games/l10n/l10n_extension.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/utils/sound_service.dart';
import 'package:mingo_games/widgets/api_error_widget.dart';
import 'package:mingo_games/widgets/congrats_overlay.dart';
import 'package:mingo_games/widgets/custom_close_button.dart';
import 'package:mingo_games/widgets/flamingo_overlay.dart';
import 'package:mingo_games/widgets/mixins/flamingo_mix_mode_mixin.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';

class ListenAndCircleScreen extends StatefulWidget {
  const ListenAndCircleScreen({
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
  State<ListenAndCircleScreen> createState() => _ListenAndCircleScreenState();
}

class _ListenAndCircleScreenState extends State<ListenAndCircleScreen>
    with
        SingleTickerProviderStateMixin,
        FlamingoMixModeMixin<ListenAndCircleScreen> {
  static const double _traceCompleteThreshold = 0.99;

  late final AnimationController _arrowBlinkController;
  Timer? _wrongResetTimer;
  Timer? _nextTimer;
  int? _circlingIndex;
  int? _activeTraceIndex;
  int _lastSeenItemIndex = -1;
  int _lastAutoPlayedIndex = -1;
  int _lastScoredIndex = -1;
  bool _speakerPressed = false;
  bool _showCongratsOverlay = false;
  String? _pronunciationAudioUrl;
  Map<int, double> _traceProgressByIndex = const <int, double>{};
  Map<int, double> _traceStartProgressByIndex = const <int, double>{};
  Map<int, double> _lastTraceProgressByIndex = const <int, double>{};

  @override
  bool get isVisible => widget.isVisible;

  @override
  bool get isMixMode => widget.gameData != null;

  @override
  void initState() {
    super.initState();
    _arrowBlinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void didUpdateWidget(covariant ListenAndCircleScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    handleVisibilityChange(oldWidget.isVisible, widget.isVisible);
    if (oldWidget.isVisible && !widget.isVisible) {
      _stopAudioAndTimers();
    }
  }

  @override
  void dispose() {
    _wrongResetTimer?.cancel();
    _nextTimer?.cancel();
    _arrowBlinkController.dispose();
    SoundService.stopAll();
    super.dispose();
  }

  void _stopAudioAndTimers() {
    _wrongResetTimer?.cancel();
    _nextTimer?.cancel();
    SoundService.stopAll();
  }

  void _onFlamingoComplete(BuildContext blocContext) {
    handleFlamingoAnimationComplete();
    _playCurrentAudioIfReady(blocContext, force: true);
  }

  Future<void> _playAudio(String audioUrl) async {
    if (!widget.isVisible || audioUrl.isEmpty) return;
    await SoundService.stop();
    await SoundService.stopPrompt();
    if (!mounted || !widget.isVisible) return;

    if (audioUrl.startsWith('http://') || audioUrl.startsWith('https://')) {
      await SoundService.playPromptUrlAndWait(
        audioUrl,
        timeout: const Duration(seconds: 5),
      );
    } else {
      await SoundService.playAndWait(audioUrl);
    }
  }

  void _playCurrentAudioIfReady(
    BuildContext blocContext, {
    bool force = false,
  }) {
    final ListenAndCircleState state =
        blocContext.read<ListenAndCircleBloc>().state;
    if (state is! ListenAndCircleLoaded) return;
    if (!force && _lastAutoPlayedIndex == state.currentItemIndex) return;
    _lastAutoPlayedIndex = state.currentItemIndex;
    unawaited(_playAudio(state.currentItem.audio));
  }

  void _submitOption(BuildContext blocContext, int index) {
    final ListenAndCircleState state =
        blocContext.read<ListenAndCircleBloc>().state;
    if (state is! ListenAndCircleLoaded || !state.canSelect) return;
    HapticFeedback.lightImpact();
    blocContext.read<ListenAndCircleBloc>().add(
      SelectListenAndCircleOption(index),
    );
  }

  void _startTrace(int index, Offset localPosition, double ringSize) {
    // Luôn kích hoạt hiển thị mũi tên hướng dẫn khi bấm vào bất cứ đâu (kể cả vòng tròn trắng và tâm chữ)
    if (_activeTraceIndex != index) {
      setState(() {
        _activeTraceIndex = index;
      });
    }

    final double? startProgress = _traceProgressFromLocalPosition(
      localPosition,
      ringSize,
    );
    if (startProgress == null) return;

    setState(() {
      _circlingIndex = index;
      _traceProgressByIndex = <int, double>{
        for (final entry in _traceProgressByIndex.entries)
          if (entry.key != index) entry.key: 0,
        index: 0.02,
      };
      _traceStartProgressByIndex = <int, double>{
        ..._traceStartProgressByIndex,
        index: startProgress,
      };
      _lastTraceProgressByIndex = <int, double>{
        ..._lastTraceProgressByIndex,
        index: startProgress,
      };
    });

    SoundService.playLoop('sounds/trace-sound.mp4');
  }

  void _updateTrace(
    BuildContext blocContext,
    int index,
    Offset localPosition,
    double ringSize,
  ) {
    final double? absoluteProgress = _traceProgressFromLocalPosition(
      localPosition,
      ringSize,
    );
    if (absoluteProgress == null) return;

    final double currentProgress = _traceProgressByIndex[index] ?? 0;
    final double lastProgress =
        _lastTraceProgressByIndex[index] ??
        _traceStartProgressByIndex[index] ??
        absoluteProgress;
    double delta = absoluteProgress - lastProgress;
    if (delta < -0.5) delta += 1;
    if (delta > 0.5) delta -= 1;
    if (delta <= 0.002 || delta > 0.22) return;

    final double progress = (currentProgress + delta).clamp(0.0, 1.0);

    setState(() {
      _circlingIndex = index;
      _traceProgressByIndex = <int, double>{
        ..._traceProgressByIndex,
        index: progress,
      };
      _lastTraceProgressByIndex = <int, double>{
        ..._lastTraceProgressByIndex,
        index: absoluteProgress,
      };
    });

    if (progress >= _traceCompleteThreshold) {
      SoundService.stopLoop();
      _submitOption(blocContext, index);
    }
  }

  void _endTrace(BuildContext blocContext, int index) {
    final double progress = _traceProgressByIndex[index] ?? 0;
    setState(() => _circlingIndex = null);
    SoundService.stopLoop();
    if (progress >= _traceCompleteThreshold) {
      _submitOption(blocContext, index);
    }
  }

  double? _traceProgressFromLocalPosition(Offset localPosition, double size) {
    final Offset center = Offset(size / 2, size / 2);
    final Offset delta = localPosition - center;
    if (delta.distance < size * 0.30) return null;
    final double angle = math.atan2(delta.dy, delta.dx);
    final double normalizedAngle = angle < 0 ? angle + math.pi * 2 : angle;
    final double counterClockwiseFromRight =
        (math.pi * 2 - normalizedAngle) % (math.pi * 2);
    return (counterClockwiseFromRight / (math.pi * 2)).clamp(0.02, 1.0);
  }

  Widget _buildSpeakerButton(
    BuildContext context,
    ListenAndCircleLoaded state,
    ScreenScaler scaler,
  ) {
    return GestureDetector(
      onTap: () => unawaited(_playAudio(state.currentItem.audio)),
      onTapDown: (_) => setState(() => _speakerPressed = true),
      onTapUp: (_) => setState(() => _speakerPressed = false),
      onTapCancel: () => setState(() => _speakerPressed = false),
      child: AnimatedScale(
        scale: _speakerPressed ? 0.92 : 1,
        duration: const Duration(milliseconds: 120),
        child: Container(
          width: scaler.s(42),
          height: scaler.s(42),
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.10),
                blurRadius: 8,
                offset: Offset(0, scaler.h(2)),
              ),
            ],
          ),
          child: Center(
            child: SvgPicture.asset(
              'assets/images/volume-custom.svg',
              width: scaler.s(25),
              height: scaler.s(25),
              colorFilter: const ColorFilter.mode(
                Color(0xFF1F2937),
                BlendMode.srcIn,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOption(
    BuildContext context,
    ListenAndCircleLoaded state,
    int index,
    ScreenScaler scaler,
  ) {
    final ListenAndCircleOption option = state.currentItem.options[index];
    final bool isSelected = state.selectedIndex == index;
    final bool isCircling = _circlingIndex == index && state.canSelect;
    final double traceProgress =
        isSelected && state.answerStatus != ListenAndCircleAnswerStatus.wrong
            ? 1
            : (_traceProgressByIndex[index] ?? 0);
    final double traceStartProgress = _traceStartProgressByIndex[index] ?? 0;
    final ListenAndCircleAnswerStatus? visibleStatus =
        isSelected ? state.answerStatus : null;
    final bool showHint = _activeTraceIndex == index;

    return Expanded(
      child: Center(
        child: _TraceableCircleAnswer(
          text: option.text,
          status: visibleStatus,
          traceProgress: traceProgress,
          traceStartProgress: traceStartProgress,
          showPencil: isCircling,
          showHint: showHint,
          scaler: scaler,
          arrowAnimation: _arrowBlinkController,
          onTraceStart:
              (Offset position, double size) =>
                  _startTrace(index, position, size),
          onTraceUpdate:
              (Offset position, double size) =>
                  _updateTrace(context, index, position, size),
          onTraceEnd: () => _endTrace(context, index),
        ),
      ),
    );
  }

  Widget _buildGameBody(
    BuildContext context,
    ListenAndCircleLoaded state,
    ScreenScaler scaler,
  ) {
    final int optionCount = math.min(state.currentItem.options.length, 2);
    final double speakerSize = scaler.s(42);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        scaler.w(22),
        scaler.h(14),
        scaler.w(22),
        scaler.h(10),
      ),
      child: Column(
        children: <Widget>[
          SizedBox(
            height: speakerSize,
            child: Center(
              child: _buildSpeakerButton(context, state, scaler),
            ),
          ),
          SizedBox(height: scaler.h(8)),
          Expanded(
            child: IgnorePointer(
              ignoring: showFlamingo && !flamingoAnimationComplete,
              child: AnimatedOpacity(
                opacity: showFlamingo && !flamingoAnimationComplete ? 0 : 1,
                duration: const Duration(milliseconds: 260),
                child: Column(
                  children: <Widget>[
                    for (int i = 0; i < optionCount; i++)
                      _buildOption(context, state, i, scaler),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(height: scaler.h(22)),
        ],
      ),
    );
  }

  Widget _buildContent(BuildContext context, ListenAndCircleState state) {
    final ScreenScaler scaler = ScreenScaler(context);

    if (state is ListenAndCircleLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state is ListenAndCircleError) {
      final bool isEmpty = state.message == 'No listen and circle items';
      return ApiErrorWidget(
        message: isEmpty ? context.l10n.no_listen_and_circle_items : null,
        onRetry:
            () => context.read<ListenAndCircleBloc>().add(
              LoadListenAndCircle(gameData: widget.gameData),
            ),
      );
    }

    if (state is ListenAndCircleLoaded) {
      return _buildGameBody(context, state, scaler);
    }

    return const SizedBox.shrink();
  }

  PreferredSizeWidget? _buildAppBar(ScreenScaler scaler) {
    if (widget.hideAppBar) return null;

    return AppBar(
      title: Text(
        widget.title ?? 'Listen and Circle',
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
      scrolledUnderElevation: 0,
      leading: Padding(
        padding: EdgeInsets.only(left: scaler.w(14)),
        child: CustomCloseButton(
          onPressed: () {
            SoundService.stopAll();
            if (widget.onComplete != null) {
              widget.onComplete!();
            } else {
              Navigator.of(
                context,
                rootNavigator: true,
              ).pushNamedAndRemoveUntil('/home', (route) => false);
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ScreenScaler scaler = ScreenScaler(context);

    return BlocProvider<ListenAndCircleBloc>(
      create:
          (_) =>
              ListenAndCircleBloc()
                ..add(LoadListenAndCircle(gameData: widget.gameData)),
      child: Builder(
        builder: (BuildContext context) {
          return CongratsOverlay(
            show: _showCongratsOverlay,
            pronunciationAudioUrl: _pronunciationAudioUrl,
            onAnimationComplete: () {
              if (!mounted) return;
              setState(() => _showCongratsOverlay = false);
              final ListenAndCircleBloc bloc =
                  context.read<ListenAndCircleBloc>();
              if (widget.onComplete != null) {
                widget.onComplete!();
              } else {
                bloc.add(const NextListenAndCircleItem());
              }
            },
            child: FlamingoOverlay(
              soundAssetPath: 'assets/sounds/listen-and-circle.mp3',
              show: showFlamingo,
              onAnimationComplete: () => _onFlamingoComplete(context),
              child: Scaffold(
                backgroundColor: Colors.white,
                appBar: _buildAppBar(scaler),
                body: Stack(
                  children: <Widget>[
                    Positioned.fill(
                      child: SvgPicture.asset(
                        'assets/images/word-scramble/bg_scramble_1.svg',
                        fit: BoxFit.cover,
                      ),
                    ),
                    SafeArea(
                      child: BlocConsumer<
                        ListenAndCircleBloc,
                        ListenAndCircleState
                      >(
                        listener: (
                          BuildContext context,
                          ListenAndCircleState state,
                        ) {
                          if (state is ListenAndCircleLoaded) {
                            if (_lastSeenItemIndex != state.currentItemIndex) {
                              _lastSeenItemIndex = state.currentItemIndex;
                              setState(() {
                                _circlingIndex = null;
                                _activeTraceIndex = null;
                                _traceProgressByIndex = const <int, double>{};
                                _traceStartProgressByIndex =
                                    const <int, double>{};
                                _lastTraceProgressByIndex = const <int, double>{};
                              });
                            }

                            checkAndShowFlamingoOnLoad(
                              shouldShow:
                                  state.currentItemIndex == 0 &&
                                  !hasShownFlamingo,
                            );

                            if (!showFlamingo &&
                                state.answerStatus ==
                                    ListenAndCircleAnswerStatus.selecting) {
                              _playCurrentAudioIfReady(context);
                            }

                            if (state.answerStatus ==
                                ListenAndCircleAnswerStatus.wrong) {
                              SoundService.play('assets/sounds/wrong-answer.mp3');
                              _wrongResetTimer?.cancel();
                              final ListenAndCircleBloc bloc =
                                  context.read<ListenAndCircleBloc>();
                              _wrongResetTimer = Timer(
                                const Duration(milliseconds: 800),
                                () {
                                  if (mounted) {
                                    setState(() {
                                      _circlingIndex = null;
                                      _activeTraceIndex = null;
                                      _traceProgressByIndex =
                                          const <int, double>{};
                                      _traceStartProgressByIndex =
                                          const <int, double>{};
                                      _lastTraceProgressByIndex =
                                          const <int, double>{};
                                    });
                                    bloc.add(
                                      const ResetListenAndCircleSelection(),
                                    );
                                  }
                                },
                              );
                            }

                            if (state.answerStatus ==
                                    ListenAndCircleAnswerStatus.correct &&
                                _lastScoredIndex != state.currentItemIndex) {
                              _lastScoredIndex = state.currentItemIndex;
                              widget.onScoreResult?.call(
                                MixModeScoreResult(
                                  score: 10,
                                  userAnswer:
                                      state
                                          .currentItem
                                          .options[state.selectedIndex ?? 0]
                                          .text,
                                  isCorrect: true,
                                ),
                              );
                              final selectedOption =
                                  state.currentItem.options[state.selectedIndex ?? 0];
                              final audioUrl =
                                  (selectedOption.audio != null &&
                                          selectedOption.audio!.isNotEmpty)
                                      ? selectedOption.audio
                                      : state.currentItem.audio;
                              Future.delayed(
                                const Duration(milliseconds: 300),
                                () {
                                  if (mounted) {
                                    setState(() {
                                      _pronunciationAudioUrl = audioUrl;
                                      _showCongratsOverlay = true;
                                    });
                                  }
                                },
                              );
                            }
                          }

                        if (state is ListenAndCircleCompleted) {
                          SoundService.stopAll();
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
                      builder: _buildContent,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}
}

class _TraceableCircleAnswer extends StatelessWidget {
  const _TraceableCircleAnswer({
    required this.text,
    required this.status,
    required this.traceProgress,
    required this.traceStartProgress,
    required this.showPencil,
    required this.showHint,
    required this.scaler,
    required this.arrowAnimation,
    required this.onTraceStart,
    required this.onTraceUpdate,
    required this.onTraceEnd,
  });

  final String text;
  final ListenAndCircleAnswerStatus? status;
  final double traceProgress;
  final double traceStartProgress;
  final bool showPencil;
  final bool showHint;
  final ScreenScaler scaler;
  final Animation<double> arrowAnimation;
  final void Function(Offset position, double size) onTraceStart;
  final void Function(Offset position, double size) onTraceUpdate;
  final VoidCallback onTraceEnd;

  @override
  Widget build(BuildContext context) {
    final double innerSize = math.min(scaler.w(232), scaler.h(194));
    final double ringSize = innerSize + scaler.w(38);
    final double pencilSize = scaler.s(31);
    final Color accentColor = switch (status) {
      ListenAndCircleAnswerStatus.correct => const Color(0xFF83D9A8),
      ListenAndCircleAnswerStatus.wrong => const Color(0xFFF79A94),
      ListenAndCircleAnswerStatus.selecting || null => const Color(0xFF88D6FF),
    };
    final Color textColor = switch (status) {
      ListenAndCircleAnswerStatus.correct => const Color(0xFF42BD7D),
      ListenAndCircleAnswerStatus.wrong => const Color(0xFFE94F48),
      ListenAndCircleAnswerStatus.selecting || null => const Color(0xFF2EA7F2),
    };
    final Offset pencilOffset = _pointOnCircle(
      ringSize,
      traceStartProgress + (traceProgress <= 0 ? 0.02 : traceProgress),
    );
    final double pencilAngle = _angleOnCircle(
      traceStartProgress + (traceProgress <= 0 ? 0.02 : traceProgress),
    );

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onPanStart:
          (DragStartDetails details) =>
              onTraceStart(details.localPosition, ringSize),
      onPanUpdate:
          (DragUpdateDetails details) =>
              onTraceUpdate(details.localPosition, ringSize),
      onPanCancel: onTraceEnd,
      onPanEnd: (_) => onTraceEnd(),
      child: SizedBox(
        width: ringSize + scaler.w(38),
        height: ringSize + scaler.h(30),
        child: Center(
          child: SizedBox(
            width: ringSize,
            height: ringSize,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: <Widget>[
                AnimatedBuilder(
                  animation: arrowAnimation,
                  builder: (BuildContext context, Widget? child) {
                    return CustomPaint(
                      size: Size.square(ringSize),
                      painter: _AnswerCirclePainter(
                        color: accentColor,
                        progressColor:
                            status == ListenAndCircleAnswerStatus.wrong
                                ? const Color(0xFFF79A94)
                                : const Color(0xFF17A8F5),
                        isSolid: status != null,
                        strokeWidth: scaler.w(22),
                        progress: traceProgress,
                        startProgress: traceStartProgress,
                        blinkProgress: arrowAnimation.value,
                        showHint: showHint,
                      ),
                    );
                  },
                ),
                Container(
                  width: innerSize,
                  height: innerSize,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.09),
                        blurRadius: 12,
                        offset: Offset(0, scaler.h(5)),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Transform.translate(
                    offset: Offset(0, _getLetterOpticalYOffset(text)),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        text.toLowerCase(),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: textColor,
                          fontSize: scaler.f(164),
                          fontWeight: FontWeight.w800,
                          fontFamily: 'Outfit',
                          height: 1,
                        ),
                      ),
                    ),
                  ),
                ),
                if (showPencil)
                  _PencilOnCircle(
                    tip: pencilOffset,
                    size: pencilSize,
                    angle: pencilAngle,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  double _getLetterOpticalYOffset(String input) {
    final String char = input.trim().toLowerCase();
    if (char.length != 1) return 0;

    switch (char) {
      // Chữ ngắn (x-height only): nằm thấp trên baseline nên cần nâng lên khoảng -14px
      case 'a':
      case 'c':
      case 'e':
      case 'm':
      case 'n':
      case 'o':
      case 'r':
      case 's':
      case 'u':
      case 'v':
      case 'w':
      case 'x':
      case 'z':
        return -scaler.h(14);
      case 'i':
        return -scaler.h(10);

      // Chữ có ascender (thân cao ở trên, bụng ở dưới): nâng nhẹ lên -4px đến -6px để cân bụng
      case 'b':
      case 'd':
      case 'f':
      case 'h':
      case 'k':
      case 't':
        return -scaler.h(4);
      case 'l':
        return -scaler.h(2);

      // Chữ có descender (bụng ở trên, chân dưới dài): giữ 0 để đuôi chữ không chạm sát viền dưới
      case 'g':
      case 'p':
      case 'q':
      case 'y':
      case 'j':
        return 0;

      default:
        return 0;
    }
  }

  Offset _pointOnCircle(double size, double progress) {
    final double radius = size / 2;
    final double angle = _angleOnCircle(progress);
    return Offset(
      radius + math.cos(angle) * radius,
      radius + math.sin(angle) * radius,
    );
  }

  double _angleOnCircle(double progress) {
    final double normalizedProgress = progress % 1.0;
    return -(math.pi * 2 * normalizedProgress);
  }
}

class _PencilOnCircle extends StatelessWidget {
  const _PencilOnCircle({
    required this.tip,
    required this.size,
    required this.angle,
  });

  final Offset tip;
  final double size;
  final double angle;

  @override
  Widget build(BuildContext context) {
    final double radialAngle = angle;
    final Offset radialOffset = Offset(
      math.cos(radialAngle) * size * 0.18,
      math.sin(radialAngle) * size * 0.18,
    );
    final Offset origin = tip + radialOffset;
    final double pointToCenterAngle = radialAngle + math.pi;

    return Positioned(
      left: origin.dx - size * 0.16,
      top: origin.dy - size * 0.84,
      width: size,
      height: size,
      child: IgnorePointer(
        child: Transform.rotate(
          angle: pointToCenterAngle + math.pi * 1.25,
          alignment: const Alignment(-0.68, 0.68),
          child: SvgPicture.asset('assets/images/Capa_1.svg'),
        ),
      ),
    );
  }
}

class _AnswerCirclePainter extends CustomPainter {
  const _AnswerCirclePainter({
    required this.color,
    required this.progressColor,
    required this.isSolid,
    required this.strokeWidth,
    required this.progress,
    required this.startProgress,
    required this.blinkProgress,
    required this.showHint,
  });

  final Color color;
  final Color progressColor;
  final bool isSolid;
  final double strokeWidth;
  final double progress;
  final double startProgress;
  final double blinkProgress;
  final bool showHint;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final double trackWidth = strokeWidth;
    final Rect circleRect = rect.deflate(trackWidth / 2);
    final Paint paint =
        Paint()
          ..color = color
          ..strokeWidth = trackWidth
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round;

    if (isSolid) {
      canvas.drawOval(circleRect, paint);
      return;
    }

    // Nếu không có showHint và chưa bắt đầu vẽ (progress <= 0), chỉ vẽ vòng tròn nét đứt mảnh giữ thẩm mỹ
    if (!showHint && progress <= 0) {
      final Paint thinPaint =
          Paint()
            ..color = color.withValues(alpha: 0.5)
            ..strokeWidth = 1.5
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round;

      final Rect thinCircleRect = rect.deflate(1.5 / 2);
      final Path path = Path()..addOval(thinCircleRect);
      const double dashLength = 5;
      const double gapLength = 5;
      for (final metric in path.computeMetrics()) {
        double distance = 0;
        while (distance < metric.length) {
          canvas.drawPath(
            metric.extractPath(distance, distance + dashLength),
            thinPaint,
          );
          distance += dashLength + gapLength;
        }
      }
      return;
    }

    // Nếu showHint hoặc đã bắt đầu vẽ:
    // 1. Vẽ vòng tròn nền (track) màu nhạt giống game trace
    final Paint trackPaint =
        Paint()
          ..color = color.withValues(alpha: 0.25)
          ..strokeWidth = trackWidth
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round;
    canvas.drawOval(circleRect, trackPaint);

    // 2. Nếu chưa hoàn thành (progress < 0.99), vẽ mũi tên hướng dẫn di chuyển nhấp nháy
    if (progress < 0.99) {
      _drawTraceHint(canvas, circleRect, trackWidth);
    }

    // 3. Nếu đang vẽ, vẽ tiến trình đè lên trên (màu đậm và to tròn)
    if (progress > 0) {
      final Paint progressPaint =
          Paint()
            ..color = progressColor
            ..strokeWidth = trackWidth
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        circleRect,
        -math.pi * 2 * startProgress,
        -math.pi * 2 * progress.clamp(0.0, 1.0),
        false,
        progressPaint,
      );
    }
  }

  void _drawTraceHint(Canvas canvas, Rect circleRect, double trackWidth) {
    // Tạo đường tròn chạy ngược chiều kim đồng hồ bắt đầu từ 0 (bên phải)
    final Path ccwCirclePath = Path()..addArc(circleRect, 0, -math.pi * 2);
    final List<ui.PathMetric> metrics = ccwCirclePath.computeMetrics().toList();
    if (metrics.isEmpty) return;
    final ui.PathMetric metric = metrics.first;

    const double initialSkip = 20.0;
    final double remaining = metric.length - initialSkip - 15.0;
    if (remaining <= 0) return;

    // Tính toán số lượng mũi tên và khoảng cách đều nhau
    final int arrowCount = (remaining / 38.0).floor().clamp(3, 15);
    final double spacing = remaining / arrowCount;

    final Paint paint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth =
              trackWidth *
              0.16; // Đầu mũi tên dày mảnh vừa vặn trong đường chạy

    for (int i = 0; i < arrowCount; i++) {
      final double t = initialSkip + spacing * i + spacing * 0.5;

      // Hiệu ứng dịch chuyển nhấp nháy tuần tự của các mũi tên (lấy cảm hứng từ game trace)
      final double arrowPos = i / (arrowCount > 1 ? arrowCount - 1 : 1);
      final double progress = blinkProgress;

      double diff = (arrowPos - progress).abs();
      if (diff > 0.5) diff = 1.0 - diff;

      final double intensity = math.max(0.0, 1.0 - (diff * 4.0));
      final double alpha = 0.15 + 0.85 * intensity;

      final ui.Tangent? tangent1 = metric.getTangentForOffset(t);
      final ui.Tangent? tangent2 = metric.getTangentForOffset(
        math.min(metric.length, t + 2.0),
      );

      if (tangent1 != null) {
        final Offset p1 = tangent1.position;
        double angle = tangent1.angle;
        if (tangent2 != null) {
          angle = math.atan2(
            tangent2.position.dy - p1.dy,
            tangent2.position.dx - p1.dx,
          );
        }

        paint.color = Colors.white.withValues(alpha: alpha);
        _drawChevron(canvas, p1, angle, paint, trackWidth);
      }
    }
  }

  void _drawChevron(
    Canvas canvas,
    Offset position,
    double angle,
    Paint paint,
    double trackWidth,
  ) {
    final double length = trackWidth * 0.36;
    final double width = trackWidth * 0.27;

    final double dx = math.cos(angle);
    final double dy = math.sin(angle);
    final double nx = -dy;
    final double ny = dx;

    final Offset p1 = Offset(
      position.dx - dx * length + nx * width,
      position.dy - dy * length + ny * width,
    );
    final Offset p2 = Offset(
      position.dx - dx * length - nx * width,
      position.dy - dy * length - ny * width,
    );

    final Path path =
        Path()
          ..moveTo(p1.dx, p1.dy)
          ..lineTo(position.dx, position.dy)
          ..lineTo(p2.dx, p2.dy);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_AnswerCirclePainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.progressColor != progressColor ||
        oldDelegate.isSolid != isSolid ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.progress != progress ||
        oldDelegate.startProgress != startProgress ||
        oldDelegate.blinkProgress != blinkProgress ||
        oldDelegate.showHint != showHint;
  }
}
