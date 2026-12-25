import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/utils/sound_service.dart';
import 'package:mingo_games/utils/speech_evaluation_service.dart';
import 'package:mingo_games/widgets/congrats_overlay.dart';
import 'package:mingo_games/services/click_sound_service.dart'
    as app_click_service;

class SpeechScoreScreen extends StatefulWidget {
  final String sentence;
  final List<SpeechEvalWord>? evaluationResult;
  final VoidCallback onContinue;
  final String? audioUrl;
  final double? overallScore; // 0–100
  final double? pronunciationScore; // 0–100
  final double? fluencyScore; // 0–100
  final double? integrityScore; // 0–100
  final double? rhythmScore; // 0–100
  final bool isLastItem;
  final String? congratsSoundAssetPath;

  const SpeechScoreScreen({
    super.key,
    required this.sentence,
    required this.onContinue,
    this.evaluationResult,
    this.audioUrl,
    this.overallScore,
    this.pronunciationScore,
    this.fluencyScore,
    this.integrityScore,
    this.rhythmScore,
    this.isLastItem = false,
    this.congratsSoundAssetPath,
  });

  factory SpeechScoreScreen.fromState({
    required String sentence,
    required dynamic state,
    required VoidCallback onContinue,
    bool isLastItem = false,
    String? congratsSoundAssetPath,
  }) {
    return SpeechScoreScreen(
      sentence: sentence,
      evaluationResult: state.evaluationResult,
      onContinue: onContinue,
      audioUrl: state.audioEvaluationUrl,
      overallScore: state.overallScore,
      pronunciationScore: state.pronunciationScore,
      fluencyScore: state.fluencyScore,
      integrityScore: state.integrityScore,
      rhythmScore: state.rhythmScore,
      isLastItem: isLastItem,
      congratsSoundAssetPath: congratsSoundAssetPath,
    );
  }

  @override
  State<SpeechScoreScreen> createState() => _SpeechScoreScreenState();
}

class _SpeechScoreScreenState extends State<SpeechScoreScreen>
    with TickerProviderStateMixin {
  bool _showCongrats = false;
  bool _showContinueButton = false;
  bool _didContinue = false;
  late final AnimationController _rotationController;
  late final AnimationController _star1Controller;
  late final AnimationController _star2Controller;
  late final AnimationController _star3Controller;
  late final Animation<double> _star1Anim;
  late final Animation<double> _star2Anim;
  late final Animation<double> _star3Anim;
  late final AnimationController _continueScaleController;
  late final Animation<double> _continueScaleAnim;

  @override
  void initState() {
    super.initState();
    _rotationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 20),
    )..repeat();

    final popTween = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.3), weight: 50),
      TweenSequenceItem(tween: Tween(begin: 1.3, end: 1.0), weight: 50),
    ]);
    _star1Controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );
    _star2Controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );
    _star3Controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );
    _star1Anim = popTween.animate(
      CurvedAnimation(parent: _star1Controller, curve: Curves.easeOut),
    );
    _star2Anim = popTween.animate(
      CurvedAnimation(parent: _star2Controller, curve: Curves.easeOut),
    );
    _star3Anim = popTween.animate(
      CurvedAnimation(parent: _star3Controller, curve: Curves.easeOut),
    );

    _continueScaleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );
    _continueScaleAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.92), weight: 50),
      TweenSequenceItem(tween: Tween(begin: 0.92, end: 1.0), weight: 50),
    ]).animate(
      CurvedAnimation(
        parent: _continueScaleController,
        curve: Curves.easeInOut,
      ),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() => _showCongrats = true);
        _star1Controller.forward();
        Future.delayed(const Duration(milliseconds: 400), () {
          if (mounted) _star2Controller.forward();
        });
        Future.delayed(const Duration(milliseconds: 800), () {
          if (mounted) _star3Controller.forward();
        });
      }
    });
  }

  @override
  void dispose() {
    _rotationController.dispose();
    _star1Controller.dispose();
    _star2Controller.dispose();
    _star3Controller.dispose();
    _continueScaleController.dispose();
    if (!_didContinue) SoundService.stop();
    super.dispose();
  }

  Future<void> _onCongratsComplete() async {
    await Future.delayed(const Duration(milliseconds: 400));

    if (widget.isLastItem) {
      await Future.delayed(const Duration(seconds: 2));
      if (mounted && !_didContinue) {
        // Only auto-continue while this score screen is still the active
        // route — if the daily-limit lock screen replaced the stack in the
        // meantime, this pop would dismiss the lock screen instead.
        final route = ModalRoute.of(context);
        if (route == null || !route.isCurrent) return;
        _didContinue = true;
        Navigator.of(context).pop();
        widget.onContinue();
      }
    } else {
      if (mounted) setState(() => _showContinueButton = true);
    }
  }

  double _computeRawScore() {
    if (widget.overallScore != null) return widget.overallScore!;
    final result = widget.evaluationResult;
    if (result == null || result.isEmpty) return 0;
    return result.fold(0.0, (s, w) => s + w.score);
  }

  String _formatScore(double raw) {
    final tenScale = (raw / 10).clamp(0.0, 10.0);
    final rounded = (tenScale * 10).round() / 10;
    if (rounded == rounded.roundToDouble()) return '${rounded.toInt()}';
    return rounded.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    final scaler = ScreenScaler(context);
    final raw = _computeRawScore();
    final overallText = _formatScore(raw);
    final pronText = _formatScore(widget.pronunciationScore ?? raw);
    final fluencyText = _formatScore(widget.fluencyScore ?? raw);
    final integrityText = _formatScore(widget.integrityScore ?? raw);
    final rhythmText = _formatScore(widget.rhythmScore ?? raw);

    // White circle: bottom edge at 70% screen height, dome shape from top
    // Use radius = 1.5 * screenWidth so it looks wide and flat at the top
    // Circle faces UP (∪): top of circle at 30% from top (= 70% from bottom),
    // center is below → curved arc at top of white area, white fills downward
    final circleRadius = scaler.screenWidth * 1.1;
    final circleTop = scaler.screenHeight * 0.3;
    final circleLeft = scaler.screenWidth / 2 - circleRadius;

    return CongratsOverlay(
      show: _showCongrats,
      onAnimationComplete: _onCongratsComplete,
      // SpeechScoreScreen already manages stopping audio in its own dispose
      // (guarded by _didContinue). Letting CongratsOverlay also stop on dispose
      // races with the next mix-mode segment's playUrl on the shared _player
      // and cuts off the next sentence's audio.
      stopSoundOnDispose: false,
      soundAssetPath: widget.congratsSoundAssetPath,
      useSequence: false,
      child: Scaffold(
        backgroundColor: const Color(0xFFDBFAFE),
        body: Stack(
          children: [
            // White circle: sits above background, behind card
            Positioned(
              top: circleTop,
              left: circleLeft,
              child: IgnorePointer(
                child: Container(
                  width: circleRadius * 2,
                  height: circleRadius * 2,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
            // Cloud pattern at bottom screen (above circle, below card)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Builder(
                  builder: (context) {
                    final double w = MediaQuery.of(context).size.width;
                    final double h = 220.0;
                    return SvgPicture.asset(
                      'assets/images/cloud-pattern.svg',
                      width: w,
                      height: h,
                      fit: BoxFit.fill,
                    );
                  },
                ),
              ),
            ),
            // Light: full screen coverage, centered, overflows edges
            Positioned(
              top: (scaler.screenHeight - scaler.screenHeight * 1.4) / 2,
              left: (scaler.screenWidth - scaler.screenHeight * 1.4) / 2,
              child: IgnorePointer(
                child: RotationTransition(
                  turns: _rotationController,
                  child: SvgPicture.asset(
                    'assets/images/light.svg',
                    width: scaler.screenHeight * 1.4,
                    height: scaler.screenHeight * 1.4,
                  ),
                ),
              ),
            ),
            // Main content
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: scaler.w(24),
                    vertical: scaler.h(16),
                  ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      // Stars + Card + Continue button
                      Stack(
                        alignment: Alignment.bottomCenter,
                        clipBehavior: Clip.none,
                        children: [
                          // Card + stars with bottom padding to reserve space for button overlap
                          Padding(
                            padding: EdgeInsets.only(bottom: scaler.h(29)),
                            child: Stack(
                              alignment: Alignment.topCenter,
                              clipBehavior: Clip.none,
                              children: [
                                // Blue card
                                Padding(
                                  padding: EdgeInsets.only(top: scaler.h(40)),
                                  child: _buildCard(
                                    scaler,
                                    overallText,
                                    pronText,
                                    fluencyText,
                                    integrityText,
                                    rhythmText,
                                  ),
                                ),
                                // Three stars overlapping the card top
                                _buildStars(scaler),
                              ],
                            ),
                          ),
                          // Continue button: fully within bounds, overlaps card bottom
                          Positioned(
                            bottom: 0,
                            left: scaler.w(20),
                            right: scaler.w(20),
                            child: AnimatedOpacity(
                              opacity: _showContinueButton ? 1.0 : 0.0,
                              duration: const Duration(milliseconds: 300),
                              child: IgnorePointer(
                                ignoring: !_showContinueButton,
                                child: _buildContinueButton(scaler),
                              ),
                            ),
                          ),
                        ],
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

  Widget _buildStars(ScreenScaler scaler) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        ScaleTransition(
          scale: _star1Anim,
          child: SvgPicture.asset(
            'assets/images/star-screen-score.svg',
            width: scaler.w(58),
          ),
        ),
        SizedBox(width: scaler.w(6)),
        ScaleTransition(
          scale: _star2Anim,
          child: SvgPicture.asset(
            'assets/images/star-screen-score.svg',
            width: scaler.w(80),
          ),
        ),
        SizedBox(width: scaler.w(6)),
        ScaleTransition(
          scale: _star3Anim,
          child: SvgPicture.asset(
            'assets/images/star-screen-score.svg',
            width: scaler.w(58),
          ),
        ),
      ],
    );
  }

  Widget _buildCard(
    ScreenScaler scaler,
    String overallText,
    String pronText,
    String fluencyText,
    String integrityText,
    String rhythmText,
  ) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF0098FA),
        borderRadius: BorderRadius.circular(scaler.r(40)),
      ),
      child: Stack(
        children: [
          // Card content
          Padding(
            padding: EdgeInsets.fromLTRB(
              scaler.w(20),
              scaler.h(56),
              scaler.w(20),
              scaler.h(24),
            ),
            child: Column(
              children: [
                _buildScoreCloud(scaler, overallText),
                SizedBox(height: scaler.h(24)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScoreCloud(ScreenScaler scaler, String scoreText) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final svgW = constraints.maxWidth;
        final svgH = svgW * 101 / 315;
        return SizedBox(
          width: svgW,
          height: svgH,
          child: Stack(
            children: [
              SvgPicture.asset(
                'assets/images/overall-score-cloud.svg',
                width: svgW,
                height: svgH,
                fit: BoxFit.fill,
              ),

              Positioned(
                left: svgW * 0.12,
                right: svgW * 0.12,
                top: svgH * -0.5,
                bottom: svgH * 0.15,
                child: Container(
                  // color: Colors.white,
                  alignment: Alignment.center,
                  child: Text(
                    'Overall Score',
                    style: TextStyle(
                      fontSize: scaler.f(18),
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF0098FA),
                      height: 1,
                    ),
                  ),
                ),
              ),

              Positioned(
                left: svgW * 0.12,
                right: svgW * 0.12,
                top: svgH * 0.35,
                bottom: svgH * 0.15,
                child: Container(
                  // color: Colors.white,
                  alignment: Alignment.center,
                  child: Text(
                    scoreText,
                    style: TextStyle(
                      fontSize: svgH * 0.50,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF0098FA),
                      height: 1,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildContinueButton(ScreenScaler scaler) {
    return SizedBox(
      width: double.infinity,
      child: GestureDetector(
        onTap: () async {
          if (_didContinue) return;
          _didContinue = true;
          await _continueScaleController.forward(from: 0);
          await app_click_service.ClickSoundService().playClick();
          await Future.delayed(const Duration(milliseconds: 300));

          if (mounted) {
            // Skip if this route was removed meanwhile (e.g. the daily-limit
            // lock screen replaced the stack during the delay).
            final route = ModalRoute.of(context);
            if (route == null || !route.isCurrent) return;
            Navigator.of(context).pop();
            widget.onContinue();
          }
        },
        child: ScaleTransition(
          scale: _continueScaleAnim,
          child: Container(
            padding: EdgeInsets.symmetric(vertical: scaler.h(10)),
            decoration: BoxDecoration(
              color: const Color(0xFFA2FB60),
              borderRadius: BorderRadius.circular(scaler.r(32)),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 4,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.arrow_circle_right,
                  color: Colors.black,
                  size: 24,
                ),
                SizedBox(width: scaler.w(10)),
                Text(
                  'CONTINUE',
                  style: TextStyle(
                    fontSize: scaler.f(24),
                    fontWeight: FontWeight.w700,
                    color: Colors.black,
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
