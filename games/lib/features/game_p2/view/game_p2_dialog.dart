import 'package:flutter/material.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/web/net_image.dart';
import 'package:mingo_games/utils/sound_service.dart';
import 'package:mingo_games/features/mix_mode/models/mix_mode_score_result.dart';
import 'package:mingo_games/widgets/congrats_overlay.dart';

enum _DisplayStep { step1, step2, step3 }

class GameP2Dialog extends StatefulWidget {
  const GameP2Dialog({super.key, required this.gameData});

  final Map<String, dynamic> gameData;

  @override
  State<GameP2Dialog> createState() => _GameP2DialogState();
}

class _GameP2DialogState extends State<GameP2Dialog>
    with WidgetsBindingObserver {
  late ScreenScaler scaler;
  _DisplayStep _currentStep = _DisplayStep.step1;
  int _sequenceVersion = 0;
  bool _showCongratsOverlay = false;
  MixModeScoreResult? _pendingResult;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startSequence();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sequenceVersion++; // Invalidate sequence
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _sequenceVersion++; // Invalidate current sequence
      SoundService.stopAll();
    } else if (state == AppLifecycleState.resumed) {
      // Restart sequence when app resumes
      _startSequence();
    }
  }

  Future<void> _startSequence() async {
    final int currentVersion = ++_sequenceVersion;

    // Đợi một chút để UI render (tăng lên 500ms để khớp với duration 400ms)
    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted || currentVersion != _sequenceVersion) return;

    // Lấy content từ gameData
    final content = widget.gameData['content'] as Map<String, dynamic>?;
    final audio1 = content?['audio1']?.toString() ?? '';
    final audio2 = content?['audio2']?.toString() ?? '';
    final text1 =
        content?['text1']?.toString() ?? content?['text']?.toString() ?? '';
    final text2 = content?['text2']?.toString() ?? '';

    // FRAME 1: Hình ảnh + Voice 1 + Delay + Voice 2
    setState(() => _currentStep = _DisplayStep.step1);

    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted || currentVersion != _sequenceVersion) return;
    if (audio1.isNotEmpty) {
      await SoundService.playUrlAndWait(audio1);
      if (!mounted || currentVersion != _sequenceVersion) return;
    }

    await Future.delayed(const Duration(seconds: 1));
    if (!mounted || currentVersion != _sequenceVersion) return;

    if (audio2.isNotEmpty) {
      await SoundService.playUrlAndWait(audio2);
      if (!mounted || currentVersion != _sequenceVersion) return;
    }

    await Future.delayed(const Duration(milliseconds: 1000));
    if (!mounted || currentVersion != _sequenceVersion) return;

    // FRAME 2: Text 1 + Voice 1
    setState(() {
      _currentStep = _DisplayStep.step2;
    });

    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted || currentVersion != _sequenceVersion) return;
    if (audio1.isNotEmpty) {
      await SoundService.playUrlAndWait(audio1);
      if (!mounted || currentVersion != _sequenceVersion) return;
    }

    await Future.delayed(const Duration(milliseconds: 1000));
    if (!mounted || currentVersion != _sequenceVersion) return;

    // FRAME 3: Text 2 + Voice 2
    setState(() {
      _currentStep = _DisplayStep.step3;
    });

    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted || currentVersion != _sequenceVersion) return;
    if (audio2.isNotEmpty) {
      await SoundService.playUrlAndWait(audio2);
      if (!mounted || currentVersion != _sequenceVersion) return;
    }

    if (!mounted || currentVersion != _sequenceVersion) return;

    _pendingResult = MixModeScoreResult(
      score: 10,
      userAnswer: [text1, text2].where((text) => text.isNotEmpty).join('|'),
      speechData: <String, dynamic>{
        'type': 'game_p2_box',
        'score': 10,
        'text1': text1,
        'text2': text2,
        'audio1': audio1,
        'audio2': audio2,
      },
      isCorrect: true,
    );
    setState(() => _showCongratsOverlay = true);
  }

  @override
  Widget build(BuildContext context) {
    scaler = ScreenScaler(context);

    final content = widget.gameData['content'] as Map<String, dynamic>?;
    final text1 =
        content?['text1']?.toString() ?? content?['text']?.toString() ?? '';
    final text2 = content?['text2']?.toString() ?? '';
    final image = content?['image']?.toString();

    return CongratsOverlay(
      show: _showCongratsOverlay,
      playComplimentAndYahoo: false,
      playWinnerSound: false,
      stopSoundOnDispose: false,
      onAnimationComplete: _popWithResult,
      child: Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.zero,
        child: Align(
          alignment: const Alignment(0, 0.3),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: scaler.w(20)),
            child: Container(
              width: scaler.w(380),
              height: scaler.h(720),
              decoration: BoxDecoration(
                color: const Color(0xFFE6F5FF),
                borderRadius: BorderRadius.circular(scaler.r(32)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 25,
                    offset: const Offset(0, 15),
                  ),
                ],
                border: Border.all(color: Colors.white, width: scaler.w(4)),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(scaler.r(28)),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 400),
                  transitionBuilder: (
                    Widget child,
                    Animation<double> animation,
                  ) {
                    return FadeTransition(
                      opacity: animation,
                      child: ScaleTransition(
                        scale: Tween<double>(begin: 0.9, end: 1.0).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOutBack,
                          ),
                        ),
                        child: child,
                      ),
                    );
                  },
                  child: _buildFrameContent(text1, text2, image),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }


  void _popWithResult() {
    if (!mounted) return;
    setState(() => _showCongratsOverlay = false);
    final route = ModalRoute.of(context);
    if (route == null || !route.isCurrent) return;
    Navigator.of(context).pop(_pendingResult);
  }

  Widget _buildFrameContent(String text1, String text2, String? image) {
    switch (_currentStep) {
      case _DisplayStep.step1:
        return Center(
          key: const ValueKey('frame1'),
          child: Padding(
            padding: EdgeInsets.all(scaler.w(30)),
            child: _buildGameImage(scaler, image),
          ),
        );
      case _DisplayStep.step2:
        return Center(
          key: const ValueKey('frame2'),
          child: _buildTextDisplay(scaler, text1, 80),
        );
      case _DisplayStep.step3:
        return Center(
          key: const ValueKey('frame3'),
          child: _buildTextDisplay(scaler, text2, 60),
        );
    }
  }

  Widget _buildTextDisplay(
    ScreenScaler scaler,
    String text,
    double baseFontSize,
  ) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: scaler.w(32)),
      width: double.infinity,
      alignment: Alignment.center,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          style: TextStyle(
            fontSize: scaler.f(baseFontSize),
            fontWeight: FontWeight.w600,
            color: const Color(0xFF0D47A1),
            fontFamily: 'Outfit',
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  Widget _buildGameImage(ScreenScaler scaler, String? imagePath) {
    Widget image;
    if (imagePath == null || imagePath.isEmpty) {
      image = Image.asset(
        'assets/images/word-scramble/rabit.png',
        fit: BoxFit.contain,
      );
    } else if (imagePath.startsWith('http://') ||
        imagePath.startsWith('https://')) {
      image = CachedNetworkImage(
        imageUrl: imagePath,
        fit: BoxFit.contain,
        placeholder:
            (context, url) => const Center(child: CircularProgressIndicator()),
        errorWidget:
            (context, url, error) => Image.asset(
              'assets/images/word-scramble/rabit.png',
              fit: BoxFit.contain,
            ),
      );
    } else {
      image = Image.asset(imagePath, fit: BoxFit.contain);
    }

    return Hero(tag: 'game_image_${imagePath ?? 'default'}', child: image);
  }
}
