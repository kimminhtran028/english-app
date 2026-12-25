import 'dart:math';
import 'package:mingo_games/core/constants/game_sound_constants.dart';
import 'package:mingo_games/features/mix_mode/models/mix_mode_score_result.dart';
import 'package:mingo_games/features/point_and_say/bloc/point_and_say_bloc.dart';
import 'package:mingo_games/features/point_and_say/bloc/point_and_say_event.dart';
import 'package:mingo_games/features/point_and_say/bloc/point_and_say_state.dart';
import 'package:mingo_games/features/point_and_say/model/point_and_say_model.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/utils/sound_service.dart';
import 'package:mingo_games/utils/speech_feedback_helper.dart';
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

class PointAndSayScreen extends StatefulWidget {
  const PointAndSayScreen({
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
  State<PointAndSayScreen> createState() => _PointAndSayScreenState();
}

class _PointAndSayScreenState extends State<PointAndSayScreen>
    with TickerProviderStateMixin, FlamingoMixModeMixin<PointAndSayScreen> {
  bool _isMicPressed = false;
  bool _isShowingScore = false;
  late final AnimationController _pointHintController;
  String? _lastPlayedPromptKey;

  /// Vị trí đầu ngón trỏ trong `hand.svg`, tính theo tỉ lệ của khung vuông mà
  /// ảnh được vẽ vào.
  ///
  /// hand.svg có viewBox 102x122 và `SvgPicture` vẽ bằng `BoxFit.contain` nên
  /// trong khung vuông SxS ảnh chỉ chiếm 102/122 = 0.836 chiều rộng, canh giữa
  /// (lệch trái 0.082S). Đầu ngón trỏ nằm ở (22.7, 9.0) trong viewBox:
  ///   dx = 0.082 + (22.7 / 102) * 0.836 = 0.268
  ///   dy = 9.0 / 122                    = 0.074
  static const double _handTipDx = 0.268;
  static const double _handTipDy = 0.074;

  /// Kích thước gốc của ảnh nền, dùng để quy đổi toạ độ % (theo ảnh) mà BE
  /// cấu hình sang toạ độ pixel trên màn hình.
  Size? _backgroundSize;
  String? _backgroundKey;
  ImageStream? _backgroundStream;
  ImageStreamListener? _backgroundListener;

  @override
  void initState() {
    super.initState();
    _pointHintController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  bool get isVisible => widget.isVisible;

  @override
  bool get isMixMode => widget.gameData != null;

  @override
  void didUpdateWidget(PointAndSayScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    handleVisibilityChange(oldWidget.isVisible, widget.isVisible);
    if (oldWidget.isVisible && !widget.isVisible) {
      SoundService.stop();
      SoundService.stopPrompt();
    }
  }

  @override
  void dispose() {
    _pointHintController.dispose();
    _detachBackgroundStream();
    if (!isMixMode) {
      SoundService.stop();
      SoundService.stopPrompt();
    }
    super.dispose();
  }

  void _onFlamingoComplete() {
    handleFlamingoAnimationComplete();
  }

  Future<void> _openScoreScreen(
    BuildContext context,
    PointAndSayLoaded state,
  ) async {
    if (_isShowingScore) return;
    _isShowingScore = true;

    final bloc = context.read<PointAndSayBloc>();
    final navigator = Navigator.of(context, rootNavigator: true);

    try {
      final compliments = GameSoundConstants.speechCompliments;
      final randomIndex = Random().nextInt(compliments.length);
      await SoundService.playAndWait(compliments[randomIndex]);
    } catch (e) {
      debugPrint('Error playing compliment sound: $e');
    }

    if (!context.mounted) return;

    navigator.push(
      MaterialPageRoute(
        builder:
            (_) => SpeechScoreScreen.fromState(
              sentence: state.currentItem.text,
              state: state,
              isLastItem: state.isLastItem,
              congratsSoundAssetPath: 'assets/sounds/yahoo_flamingo_sound.mp3',
              onContinue: () {
                widget.onScoreResult?.call(
                  MixModeScoreResult.fromState(
                    target: state.currentItem.text,
                    state: state,
                    type: 'point-and-say',
                  ),
                );
                _isShowingScore = false;
                if (state.isLastItem && widget.onComplete != null) {
                  widget.onComplete!();
                } else {
                  bloc.add(NextPointAndSayItem());
                }
              },
            ),
      ),
    );
  }

  void _detachBackgroundStream() {
    if (_backgroundStream != null && _backgroundListener != null) {
      _backgroundStream!.removeListener(_backgroundListener!);
    }
    _backgroundStream = null;
    _backgroundListener = null;
  }

  /// Lắng nghe ảnh nền để lấy kích thước gốc (width/height của file ảnh).
  /// Không có kích thước này thì không thể biết ảnh bị `BoxFit.cover` crop
  /// bao nhiêu, và toạ độ hotspot sẽ lệch.
  void _resolveBackgroundSize(String imagePath) {
    if (imagePath == _backgroundKey) return;
    _backgroundKey = imagePath;
    _detachBackgroundStream();
    if (_backgroundSize != null) {
      setState(() => _backgroundSize = null);
    }
    if (imagePath.isEmpty) return;

    final ImageProvider provider =
        imagePath.startsWith('http://') || imagePath.startsWith('https://')
            ? CachedNetworkImageProvider(imagePath)
            : AssetImage(imagePath) as ImageProvider;

    final ImageStream stream = provider.resolve(ImageConfiguration.empty);
    final ImageStreamListener listener = ImageStreamListener(
      (ImageInfo info, bool _) {
        final Size size = Size(
          info.image.width.toDouble(),
          info.image.height.toDouble(),
        );
        if (!mounted || _backgroundKey != imagePath) return;
        if (_backgroundSize == size) return;
        setState(() => _backgroundSize = size);
      },
      onError: (Object error, StackTrace? stack) {
        debugPrint('PointAndSay: cannot resolve background size - $error');
      },
    );
    stream.addListener(listener);
    _backgroundStream = stream;
    _backgroundListener = listener;
  }

  /// Vùng thực tế mà ảnh nền chiếm sau khi được vẽ bằng [BoxFit.cover].
  /// Với `cover`, ảnh được scale theo cạnh lớn hơn rồi crop ở giữa nên gốc toạ
  /// độ của ảnh KHÔNG trùng gốc toạ độ của container.
  Rect _backgroundPaintRect(Size container) {
    final Size? image = _backgroundSize;
    if (image == null || image.width <= 0 || image.height <= 0) {
      return Offset.zero & container;
    }
    final double scale = max(
      container.width / image.width,
      container.height / image.height,
    );
    final double width = image.width * scale;
    final double height = image.height * scale;
    return Rect.fromLTWH(
      (container.width - width) / 2,
      (container.height - height) / 2,
      width,
      height,
    );
  }

  Widget _buildBackground(String imagePath) {
    if (imagePath.isEmpty) return const SizedBox.shrink();
    if (imagePath.startsWith('http://') || imagePath.startsWith('https://')) {
      return CachedNetworkImage(
        imageUrl: imagePath,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        placeholder: (_, __) => const Center(child: CircularProgressIndicator()),
        errorWidget:
            (_, __, ___) => Image.asset(
              'assets/images/background_EN68.jpg',
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
            ),
      );
    }
    return Image.asset(
      imagePath,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
    );
  }

  Widget _buildHandLayer(
    BuildContext context,
    ScreenScaler scaler,
    PointAndSayItem item,
    bool isPromptVisible,
  ) {
    if (isPromptVisible) {
      return const Positioned.fill(child: SizedBox.shrink());
    }

    return Positioned.fill(
      child: LayoutBuilder(
        builder: (context, constraints) {
          // +20% larger hand
          final double handSize = scaler.w(91).clamp(67.0, 110.0).toDouble();
          final double rippleSize = handSize * 1.08;
          final double targetWidth = rippleSize;
          final double targetHeight = rippleSize + handSize * 0.34;

          // item.x / item.y là % TÍNH THEO ẢNH NỀN, không phải theo container.
          // Ảnh được vẽ bằng BoxFit.cover nên phải quy đổi qua vùng ảnh thực tế.
          final Rect imageRect = _backgroundPaintRect(
            Size(constraints.maxWidth, constraints.maxHeight),
          );
          // Tâm của vòng ripple (điểm mà ngón tay chỉ vào).
          final double centerX = (imageRect.left + imageRect.width * item.x)
              .clamp(0.0, constraints.maxWidth)
              .toDouble();
          final double centerY = (imageRect.top + imageRect.height * item.y)
              .clamp(0.0, constraints.maxHeight)
              .toDouble();
          // Ripple nằm cách mép trên của target một đoạn handSize * 0.12.
          final double left = centerX - targetWidth / 2;
          final double top = centerY - (handSize * 0.12 + rippleSize / 2);

          return Stack(
            clipBehavior: Clip.none,
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 450),
                curve: Curves.easeOutCubic,
                left: left,
                top: top,
                child: IgnorePointer(
                  ignoring: isPromptVisible || showFlamingo,
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: () {
                      context.read<PointAndSayBloc>().add(OpenPointPrompt());
                    },
                    child: SizedBox(
                      width: targetWidth,
                      height: targetHeight,
                      child: AnimatedBuilder(
                        animation: _pointHintController,
                        builder: (context, child) {
                          final double progress = _pointHintController.value;
                          final double secondProgress = (progress + 0.48) % 1.0;
                          final double pressCurve =
                              Curves.easeInOut.transform(progress);
                          final double handDip =
                              progress < 0.48
                                  ? pressCurve * scaler.h(11)
                                  : (1 - pressCurve) * scaler.h(11);

                          // Tâm của vòng ripple = điểm hotspot mà BE cấu hình.
                          final double rippleCenterX = targetWidth / 2;
                          final double rippleCenterY =
                              handSize * 0.12 + rippleSize / 2;
                          final double handBoxSize = handSize * 0.62;

                          return Stack(
                            clipBehavior: Clip.none,
                            alignment: Alignment.topCenter,
                            children: [
                              Positioned(
                                top: handSize * 0.12,
                                child: _RippleCircle(
                                  size: rippleSize,
                                  progress: progress,
                                  color: const Color(0xFF0077D9),
                                ),
                              ),
                              Positioned(
                                top: handSize * 0.12,
                                child: _RippleCircle(
                                  size: rippleSize,
                                  progress: secondProgress,
                                  color: const Color(0xFF0077D9),
                                ),
                              ),
                              // Đặt khung ảnh sao cho ĐẦU NGÓN TRỎ trùng tâm
                              // ripple, thay vì căn giữa cả bàn tay.
                              Positioned(
                                left:
                                    rippleCenterX -
                                    _handTipDx * handBoxSize,
                                top:
                                    rippleCenterY -
                                    _handTipDy * handBoxSize +
                                    handDip,
                                child: Transform.scale(
                                  scale: 1.0 + (pressCurve * 0.05),
                                  child: SvgPicture.asset(
                                    'assets/images/hand.svg',
                                    width: handBoxSize,
                                    height: handBoxSize,
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// cloud-txt1: Uses cloud-txt1.svg — blue cloud with tail, shown immediately on tap.
  /// The SvgPicture is the base of the Stack to ensure the natural aspect ratio (294:109) is kept.
  Widget _buildCloudQuestion(ScreenScaler scaler, PointAndSayLoaded state, double targetWidth) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () {
        final audio = state.currentItem.audio;
        if (audio != null && audio.isNotEmpty) {
          SoundService.stopPrompt();
          SoundService.playUrl(audio);
        }
      },
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          // SvgPicture defines the size of the Stack naturally preserving aspect ratio
          SvgPicture.asset(
            'assets/images/cloud-txt1.svg',
            width: targetWidth,
            fit: BoxFit.contain,
          ),
          Positioned.fill(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                scaler.w(52), // generous left margin to clear the cloud tail
                scaler.h(10), // adjusted for vertical visual alignment
                scaler.w(28),
                scaler.h(20),
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.volume_up_rounded,
                        size: scaler.w(26),
                        color: Colors.white,
                      ),
                      SizedBox(width: scaler.w(10)),
                      Text(
                        state.currentItem.question,
                        style: TextStyle(
                          fontSize: scaler.f(20),
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          fontFamily: 'Montserrat',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// cloud-txt2 content only — no position or animation logic here.
  /// Always shows VoiceVisualizer (while waiting/listening) or answer text (after scoring).
  /// SvgPicture is the base of the Stack to ensure natural aspect ratio (294:143) is kept.
  Widget _buildCloudAnswerContent(
    ScreenScaler scaler,
    PointAndSayLoaded state,
    PointAndSayBloc bloc,
    double targetWidth,
  ) {
    final bool isListening = state.micState == PointAndSayMicState.listening;
    final bool isProcessing = state.micState == PointAndSayMicState.processing;
    final bool hasAnswer = state.isAnswerVisible;

    Widget innerContent;
    if (hasAnswer) {
      final List<TextSpan> spans = SpeechFeedbackHelper.buildSpeechFeedbackSpans(
        sentence: state.currentItem.text,
        userAnswer:
            state.userAnswer.isNotEmpty
                ? state.userAnswer
                : state.currentItem.text,
        status: SpeechFeedbackStatus.correct,
        evaluationResult: state.evaluationResult,
      );

      innerContent = FittedBox(
        fit: BoxFit.scaleDown,
        child: RichText(
          textAlign: TextAlign.center,
          text: TextSpan(
            style: TextStyle(
              fontSize: scaler.f(28),
              fontWeight: FontWeight.w800,
              fontFamily: 'Outfit',
              height: 1.15,
            ),
            children: spans,
          ),
        ),
      );
    } else {
      innerContent = AnimatedOpacity(
        opacity: isProcessing ? 0.0 : 1.0,
        duration: const Duration(milliseconds: 200),
        child: VoiceVisualizer(
          scaler: scaler,
          dbStream: bloc.dbLevelStream,
          isListening: isListening,
        ),
      );
    }

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        // SvgPicture defines the size of the Stack naturally preserving aspect ratio
        SvgPicture.asset(
          'assets/images/cloud-txt2.svg',
          width: targetWidth,
          fit: BoxFit.contain,
        ),
        Positioned.fill(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              scaler.w(28),
              scaler.h(36),
              scaler.w(28),
              scaler.h(12),
            ),
            child: Center(child: innerContent),
          ),
        ),
      ],
    );
  }

  /// Only the blue question cloud. Answer cloud is handled by _buildAnswerCloudOverlay.
  Widget _buildPromptPanel(ScreenScaler scaler, PointAndSayLoaded state) {
    final double targetWidth = (scaler.w(340)).clamp(200.0, scaler.screenWidth - scaler.w(32)).toDouble();
    return Positioned(
      top: scaler.h(14),
      left: 0,
      right: 0,
      child: Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: targetWidth,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            child:
                state.isPromptVisible
                    ? _buildCloudQuestion(scaler, state, targetWidth)
                    : const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }

  /// White answer cloud (cloud-txt2) that starts near the mic and flies up below the blue cloud.
  /// Uses AnimatedPositioned inside a LayoutBuilder to know the available body height.
  Widget _buildAnswerCloudOverlay(
    BuildContext context,
    ScreenScaler scaler,
    PointAndSayLoaded state,
    PointAndSayBloc bloc,
  ) {
    if (!state.isPromptVisible) return const SizedBox.shrink();

    final bool isAnswerVisible = state.isAnswerVisible;

    return Positioned.fill(
      child: LayoutBuilder(
        builder: (ctx, constraints) {
          final double availH = constraints.maxHeight;
          final double availW = constraints.maxWidth;

          // Align width to match blue cloud
          final double targetWidth = (scaler.w(340)).clamp(200.0, availW - scaler.w(32)).toDouble();
          final double leftPos = (availW - targetWidth) / 2;

          // Natural heights calculated using aspect ratios defined by viewBoxes
          final double blueCloudHeight = targetWidth * (109.0 / 294.0);
          final double whiteCloudHeight = targetWidth * (143.0 / 294.0);

          // Blue cloud top top is scaler.h(14), plus its height, plus gap scaler.h(10)
          final double belowBlueCloudTop = scaler.h(14) + blueCloudHeight + scaler.h(10);

          // Near mic: we place the cloud bottom at exactly 12dp above the top edge of the mic button
          // Top edge of the mic button is at: availH - bottomOffset(18) - micHeight(178) + micButtonTop(76)
          final double micButtonTopEdge = availH - scaler.h(18) - scaler.h(178) + scaler.h(76);
          final double nearMicTop = micButtonTopEdge - whiteCloudHeight - scaler.h(12);

          return Stack(
            clipBehavior: Clip.none,
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 520),
                curve: Curves.easeOutCubic,
                left: leftPos,
                width: targetWidth,
                top: isAnswerVisible ? belowBlueCloudTop : nearMicTop,
                child: _buildCloudAnswerContent(scaler, state, bloc, targetWidth),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Mic controls — shown immediately when prompt is visible (Phase 1).
  /// Student speaks → answer is scored → cloud-txt2 flies up.
  Widget _buildMicControls(
    BuildContext context,
    ScreenScaler scaler,
    PointAndSayLoaded state,
  ) {
    if (!state.isPromptVisible) return const SizedBox.shrink();

    final bloc = context.read<PointAndSayBloc>();
    final bool isListening = state.micState == PointAndSayMicState.listening;
    final bool isProcessing = state.micState == PointAndSayMicState.processing;
    final bool hasError = state.answerStatus == PointAndSayAnswerStatus.error;
    final bool isScored = state.answerStatus == PointAndSayAnswerStatus.scored;

    // Hide mic after scoring (cloud-txt2 is flying up / score screen opening)
    if (isScored) return const SizedBox.shrink();

    String label;
    if (isProcessing) {
      label = 'Processing...';
    } else if (isListening) {
      label = 'Listening...';
    } else if (hasError) {
      label = 'Tap to retry';
    } else {
      label = 'Tap to say';
    }

    return Positioned(
      left: 0,
      right: 0,
      bottom: scaler.h(18),
      child: SizedBox(
        height: scaler.h(178),
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            // Voice visualizer is shown inside the white answer cloud — hidden here to avoid duplication
            Positioned(
              top: 0,
              child: AnimatedOpacity(
                opacity: 0.0,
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
            ),
            // Mic button
            Positioned(
              top: scaler.h(76),
              child: GestureDetector(
                onTapDown: (_) => setState(() => _isMicPressed = true),
                onTapCancel: () => setState(() => _isMicPressed = false),
                onTapUp: (_) => setState(() => _isMicPressed = false),
                onTap: () {
                  if (isProcessing) return;
                  if (hasError) {
                    bloc.add(RetryPointAndSayItem());
                    return;
                  }
                  if (isListening) {
                    bloc.add(StopPointAndSayListening());
                  } else {
                    bloc.add(StartPointAndSayListening());
                  }
                },
                child: AnimatedScale(
                  scale: _isMicPressed ? 1.12 : 1.0,
                  duration: const Duration(milliseconds: 140),
                  child: Container(
                    width: scaler.w(70),
                    height: scaler.h(70),
                    decoration: BoxDecoration(
                      color:
                          isListening
                              ? const Color(0xFF0098FA)
                              : Colors.white,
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
                                width: isListening
                                    ? scaler.w(34)
                                    : scaler.w(30),
                                height: isListening
                                    ? scaler.h(34)
                                    : scaler.h(35),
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
            ),
            // Label
            Positioned(
              top: scaler.h(152),
              child: AnimatedSwitcher(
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
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoaded(BuildContext context, PointAndSayLoaded state) {
    final scaler = ScreenScaler(context);
    if (state.background != _backgroundKey) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _resolveBackgroundSize(state.background);
      });
    }
    final bool blockGame = showFlamingo || !widget.isVisible;
    final bloc = context.read<PointAndSayBloc>();

    return Stack(
      fit: StackFit.expand,
      children: [
        _buildBackground(state.background),
        Positioned.fill(
          child: AnimatedOpacity(
            opacity: state.isPromptVisible ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 220),
            child: IgnorePointer(
              child: Container(
                color: Colors.black.withValues(alpha: 0.10),
              ),
            ),
          ),
        ),
        _buildHandLayer(
          context,
          scaler,
          state.currentItem,
          state.isPromptVisible || blockGame,
        ),
        // Blue question cloud (top area)
        _buildPromptPanel(scaler, state),
        // White answer cloud: starts near mic, flies up to below blue cloud after scoring
        _buildAnswerCloudOverlay(context, scaler, state, bloc),
        _buildMicControls(context, scaler, state),
      ],
    );
  }

  Widget _buildError(BuildContext context, String message) {
    final scaler = ScreenScaler(context);
    return Center(
      child: Padding(
        padding: scaler.pa(24),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: const Color(0xFF1C274C),
            fontSize: scaler.f(18),
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create:
          (_) =>
              PointAndSayBloc(gameData: widget.gameData)
                ..add(LoadPointAndSay(gameData: widget.gameData)),
      child: Builder(
        builder: (context) {
          return FlamingoOverlay(
            soundAssetPath: 'assets/sounds/point-and-say.mp3',
            show: showFlamingo,
            onAnimationComplete: _onFlamingoComplete,
            child: Scaffold(
              backgroundColor: const Color(0xFFE6F5FF),
              appBar:
                  widget.hideAppBar
                      ? null
                      : AppBar(
                        centerTitle: true,
                        title: Text(
                          widget.title ?? 'Point and Say',
                          style: const TextStyle(
                            color: Color(0xFF2EABFB),
                            fontWeight: FontWeight.w600,
                            fontSize: 20,
                          ),
                        ),
                        backgroundColor: Colors.white,
                        elevation: 0,
                        leading: Padding(
                          padding: const EdgeInsets.only(left: 16),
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
              body: SafeArea(
                top: !widget.hideAppBar,
                bottom: false,
                child: BlocConsumer<PointAndSayBloc, PointAndSayState>(
                  listener: (context, state) {
                    if (state is PointAndSayLoaded) {
                      checkAndShowFlamingoOnLoad(
                        shouldShow: !hasShownFlamingo && widget.isVisible,
                      );

                      if (state.answerStatus == PointAndSayAnswerStatus.none) {
                        _isShowingScore = false;
                      }

                      // Play audio when prompt first opens for this item
                      final promptKey =
                          '${state.recordIndex}_${state.currentIndex}_${state.currentItem.id}';
                      if (state.isPromptVisible &&
                          widget.isVisible &&
                          _lastPlayedPromptKey != promptKey) {
                        _lastPlayedPromptKey = promptKey;
                        final audio = state.currentItem.audio;
                        if (audio != null && audio.isNotEmpty) {
                          Future.delayed(const Duration(milliseconds: 300), () {
                            if (mounted && widget.isVisible) {
                              SoundService.stopPrompt();
                              SoundService.playUrl(audio);
                            }
                          });
                        }
                      }

                      // When scored: reveal cloud-txt2, then open score screen after animation
                      if (state.answerStatus ==
                              PointAndSayAnswerStatus.scored &&
                          widget.isVisible &&
                          !state.isAnswerVisible) {
                        final bloc = context.read<PointAndSayBloc>();
                        // Step 1: reveal answer cloud (fly-up animation)
                        bloc.add(RevealPointAndSayAnswer());
                        // Step 2: open score screen after animation completes
                        // Capture state snapshot to avoid stale reference across async gap
                        final scoredState = state;
                        final capturedContext = context;
                        Future.delayed(const Duration(milliseconds: 700), () {
                          if (mounted && widget.isVisible && capturedContext.mounted) {
                            _openScoreScreen(capturedContext, scoredState);
                          }
                        });
                      }
                    } else if (state is PointAndSayCompleted) {
                      if (widget.onComplete != null) {
                        widget.onComplete!();
                      } else {
                        Navigator.of(
                          context,
                          rootNavigator: true,
                        ).pushNamedAndRemoveUntil('/home', (route) => false);
                      }
                    }
                  },
                  builder: (context, state) {
                    if (state is PointAndSayLoading) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (state is PointAndSayError) {
                      return _buildError(context, state.message);
                    }
                    if (state is PointAndSayLoaded) {
                      return _buildLoaded(context, state);
                    }
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}



// ─────────────────────────────────────────────
// Ripple animation widget
// ─────────────────────────────────────────────

class _RippleCircle extends StatelessWidget {
  const _RippleCircle({
    required this.size,
    required this.progress,
    required this.color,
  });

  final double size;
  final double progress;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final double eased = Curves.easeOut.transform(progress);
    final double circleSize = size * (0.36 + eased * 0.64);
    final double opacity = (1 - eased).clamp(0.0, 1.0).toDouble() * 0.76;

    return SizedBox(
      width: size,
      height: size,
      child: Center(
        child: Container(
          width: circleSize,
          height: circleSize,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: color.withValues(alpha: opacity),
              width: size * 0.055,
            ),
          ),
        ),
      ),
    );
  }
}
