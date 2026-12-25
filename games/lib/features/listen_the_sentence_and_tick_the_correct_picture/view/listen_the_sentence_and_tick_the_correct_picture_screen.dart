import 'package:mingo_games/web/net_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mingo_games/core/constants/app_icons.dart';
import 'package:lottie/lottie.dart';

import '../../../utils/screen_scaler.dart';
import '../../../utils/sound_service.dart';
import '../../../widgets/custom_close_button.dart';
import '../../../widgets/congrats_overlay.dart';
import '../../../widgets/flamingo_overlay.dart';
import '../../../widgets/mixins/flamingo_mix_mode_mixin.dart';
import '../bloc/listen_the_sentence_and_tick_the_correct_picture_bloc.dart';
import '../bloc/listen_the_sentence_and_tick_the_correct_picture_event.dart';
import '../bloc/listen_the_sentence_and_tick_the_correct_picture_state.dart';

class _DashedLinePainter extends CustomPainter {
  final Color color;
  const _DashedLinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = color
          ..strokeWidth = 1.5;
    double x = 0;
    const dashWidth = 4.0;
    const dashSpace = 3.0;
    while (x < size.width) {
      canvas.drawLine(
        Offset(x, size.height / 2),
        Offset(x + dashWidth, size.height / 2),
        paint,
      );
      x += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(_DashedLinePainter old) => old.color != color;
}

class ListenTheSentenceAndTickTheCorrectPictureScreen extends StatelessWidget {
  final Map<String, dynamic>? gameData;
  final VoidCallback? onComplete;
  final bool hideAppBar;
  final bool isVisible;
  final String? title;

  const ListenTheSentenceAndTickTheCorrectPictureScreen({
    super.key,
    this.gameData,
    this.onComplete,
    this.hideAppBar = false,
    this.isVisible = true,
    this.title,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create:
          (_) =>
              ListenTheSentenceAndTickTheCorrectPictureBloc()
                ..add(LoadGame(gameData: gameData)),
      child: _ListenTheSentenceAndTickTheCorrectPictureView(
        gameData: gameData,
        onComplete: onComplete,
        hideAppBar: hideAppBar,
        isVisible: isVisible,
        title: title,
      ),
    );
  }
}

class _ListenTheSentenceAndTickTheCorrectPictureView extends StatefulWidget {
  const _ListenTheSentenceAndTickTheCorrectPictureView({
    this.gameData,
    this.onComplete,
    this.hideAppBar = false,
    this.isVisible = true,
    this.title,
  });

  final Map<String, dynamic>? gameData;
  final VoidCallback? onComplete;
  final bool hideAppBar;
  final bool isVisible;
  final String? title;

  @override
  State<_ListenTheSentenceAndTickTheCorrectPictureView> createState() =>
      _ListenTheSentenceAndTickTheCorrectPictureViewState();
}

class _ListenTheSentenceAndTickTheCorrectPictureViewState
    extends State<_ListenTheSentenceAndTickTheCorrectPictureView>
    with FlamingoMixModeMixin<_ListenTheSentenceAndTickTheCorrectPictureView> {
  late ScreenScaler scaler;

  bool _showCorrectFlamingo = false;
  bool _audioButtonPressed = false;
  bool _initialAudioTriggered = false;
  String? _pronunciationAudioUrl;

  int _lastSeenIndex = -1;
  AnswerStatus _lastAnswerStatus = AnswerStatus.none;

  @override
  bool get isVisible => widget.isVisible;

  @override
  bool get isMixMode => widget.gameData != null;

  @override
  void didUpdateWidget(
    _ListenTheSentenceAndTickTheCorrectPictureView oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);
    handleVisibilityChange(oldWidget.isVisible, widget.isVisible);
    if (oldWidget.isVisible && !widget.isVisible) {
      SoundService.stopAll();
    }
    if (!oldWidget.isVisible && widget.isVisible) {
      _maybeTriggerInitialAudio();
    }
  }

  void _maybeTriggerInitialAudio() {
    if (_initialAudioTriggered) return;
    if (!widget.isVisible) return;
    final blocState =
        context.read<ListenTheSentenceAndTickTheCorrectPictureBloc>().state;
    if (blocState is! ListenTheSentenceAndTickTheCorrectPictureLoaded) return;
    if (!hasShownFlamingo) return;
    _initialAudioTriggered = true;
    handleFlamingoAnimationComplete();
    final bloc = context.read<ListenTheSentenceAndTickTheCorrectPictureBloc>();
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) bloc.add(const PlayAudio());
    });
  }

  @override
  void dispose() {
    if (!isMixMode) {
      SoundService.stopAll();
    }
    super.dispose();
  }

  void _onIntroFlamingoComplete() {
    _initialAudioTriggered = true;
    handleFlamingoAnimationComplete();
    Future.delayed(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<ListenTheSentenceAndTickTheCorrectPictureBloc>().add(
        const PlayAudio(),
      );
    });
  }

  Widget _buildChoiceButton() {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        context.read<ListenTheSentenceAndTickTheCorrectPictureBloc>().add(
          const PlayAudio(),
        );
      },
      onTapDown: (_) => setState(() => _audioButtonPressed = true),
      onTapUp: (_) => setState(() => _audioButtonPressed = false),
      onTapCancel: () => setState(() => _audioButtonPressed = false),
      child: AnimatedScale(
        scale: _audioButtonPressed ? 0.9 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: Container(
          width: scaler.s(56),
          height: scaler.s(56),
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.10),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Center(
            child: Icon(
              MingCute.volume_line,
              size: scaler.f(28),
              color: const Color(0xFF1F2937),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCircleIndicator(
    int index,
    ListenTheSentenceAndTickTheCorrectPictureLoaded state,
  ) {
    final isSelected = state.selectedIndex == index;

    final isCorrect = isSelected && state.answerStatus == AnswerStatus.correct;
    final isWrong = isSelected && state.answerStatus == AnswerStatus.wrong;

    Color borderColor = const Color(0xFFD1D5DB);
    Color bgColor = Colors.white;
    double borderWidth = 0;
    if (isCorrect) {
      borderColor = const Color(0xFF3DC485);
      bgColor = const Color(0xFFDCFCE7);
      borderWidth = 2.5;
    } else if (isWrong) {
      borderColor = const Color(0xFFE05348);
      bgColor = const Color(0xFFFFEEED);
      borderWidth = 2.5;
    }

    return Container(
      width: scaler.s(44),
      height: scaler.s(44),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: bgColor,
        border: Border.all(color: borderColor, width: borderWidth),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child:
          (isCorrect || isWrong)
              ? Center(
                child: SvgPicture.asset(
                  isCorrect
                      ? 'assets/images/button-check.svg'
                      : 'assets/images/button-x.svg',
                  width: scaler.s(26),
                  height: scaler.s(26),
                ),
              )
              : null,
    );
  }

  Widget _buildOptionCard(
    BuildContext context,
    int index,
    ListenTheSentenceAndTickTheCorrectPictureLoaded state, {
    bool hideIndicator = false,
  }) {
    final isSelected = state.selectedIndex == index;
    final isAnswered = state.answerStatus != AnswerStatus.none;
    final isCorrect = state.answerStatus == AnswerStatus.correct && isSelected;
    final isWrong = state.answerStatus == AnswerStatus.wrong && isSelected;

    Color borderColor = const Color(0xFFE5E7EB);
    double borderWidth = 1.5;
    if (isCorrect) {
      borderColor = const Color(0xFF3DC485);
      borderWidth = 3;
    } else if (isWrong) {
      borderColor = const Color(0xFFE05348);
      borderWidth = 3;
    }

    final pictures = state.currentItem.options;
    final imageUrl = index < pictures.length ? pictures[index] : '';

    return GestureDetector(
      onTap:
          isAnswered
              ? null
              : () {
                HapticFeedback.lightImpact();
                context
                    .read<ListenTheSentenceAndTickTheCorrectPictureBloc>()
                    .add(SubmitAnswer(index));
              },
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (!hideIndicator) ...[
            SizedBox(
              width: scaler.s(56),
              child: Center(child: _buildCircleIndicator(index, state)),
            ),
            CustomPaint(
              painter: const _DashedLinePainter(color: Color(0xFFB0D8F5)),
              size: Size(scaler.w(14), 2),
            ),
          ],
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(scaler.r(16)),
                border: Border.all(color: borderColor, width: borderWidth),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xffC2E6FE),
                    blurRadius: 0,
                    offset: Offset(0, scaler.h(7)),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              padding: EdgeInsets.all(scaler.s(8)),
              child:
                  imageUrl.isEmpty
                      ? SizedBox(
                        height: scaler.h(90),
                        child: Container(color: Colors.grey.shade50),
                      )
                      : ClipRRect(
                        borderRadius: BorderRadius.circular(scaler.r(30)),
                        child: Stack(
                          children: [
                            CachedNetworkImage(
                              imageUrl: imageUrl,
                              height: double.infinity,
                              width: double.infinity,
                              placeholder:
                                  (_, __) => Container(
                                    color: Colors.grey.shade50,
                                    child: const Center(
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                  ),
                              errorWidget:
                                  (_, __, ___) => Container(
                                    color: Colors.grey.shade100,
                                    child: const Icon(
                                      Icons.image_not_supported_outlined,
                                      color: Colors.grey,
                                    ),
                                  ),
                            ),
                            if (isCorrect)
                              Positioned(
                                top: scaler.h(20),
                                left: scaler.w(10),
                                child: Lottie.asset(
                                  'assets/animations/correct.json',
                                  repeat: true,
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

  @override
  Widget build(BuildContext context) {
    scaler = ScreenScaler(context);
    final isMixMode = widget.gameData != null;

    return CongratsOverlay(
      show: _showCorrectFlamingo,
      pronunciationAudioUrl: _pronunciationAudioUrl,
      onAnimationComplete: () {
        context.read<ListenTheSentenceAndTickTheCorrectPictureBloc>().add(
          const CongratsOverlayComplete(),
        );
        setState(() => _showCorrectFlamingo = false);
      },
      child: FlamingoOverlay(
        show: showFlamingo,
        soundAssetPath: 'assets/sounds/listen-and-tick-the-correct-picture.mp3',
        onAnimationComplete: _onIntroFlamingoComplete,
        child: Scaffold(
          backgroundColor: Colors.white,
          appBar:
              widget.hideAppBar
                  ? null
                  : AppBar(
                    backgroundColor: Colors.white,
                    elevation: 0,
                    scrolledUnderElevation: 0,
                    centerTitle: true,
                    leading: Padding(
                      padding: EdgeInsets.only(left: scaler.w(16)),
                      child: CustomCloseButton(
                        onPressed: () {
                          SoundService.stopAll();
                          Navigator.of(
                            context,
                            rootNavigator: true,
                          ).pushNamedAndRemoveUntil('/home', (route) => false);
                        },
                      ),
                    ),
                    title: Text(
                      widget.title ?? 'Listen Sentence & Tick Picture',
                      style: TextStyle(
                        fontSize: scaler.f(20),
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF2EABFB),
                      ),
                    ),
                    iconTheme: const IconThemeData(color: Color(0xFF0098FA)),
                  ),
          body: SafeArea(
            child: BlocConsumer<
              ListenTheSentenceAndTickTheCorrectPictureBloc,
              ListenTheSentenceAndTickTheCorrectPictureState
            >(
              listener: (context, state) {
                if (state
                    is ListenTheSentenceAndTickTheCorrectPictureCompleted) {
                  SoundService.stopAll();
                  if (widget.onComplete != null) {
                    widget.onComplete!();
                  } else {
                    Navigator.of(
                      context,
                      rootNavigator: true,
                    ).pushNamedAndRemoveUntil('/home', (route) => false);
                  }
                  return;
                }

                if (state is! ListenTheSentenceAndTickTheCorrectPictureLoaded) {
                  return;
                }

                final shouldShowFlamingo =
                    isMixMode
                        ? !hasShownFlamingo
                        : (!hasShownFlamingo &&
                            state.currentIndex == 0 &&
                            state.answerStatus == AnswerStatus.none);
                checkAndShowFlamingoOnLoad(shouldShow: shouldShowFlamingo);

                if (!_initialAudioTriggered && !shouldShowFlamingo) {
                  _maybeTriggerInitialAudio();
                }

                if (state.currentIndex != _lastSeenIndex &&
                    _lastSeenIndex >= 0) {
                  final bloc =
                      context
                          .read<
                            ListenTheSentenceAndTickTheCorrectPictureBloc
                          >();
                  Future.delayed(const Duration(milliseconds: 500), () {
                    if (mounted) bloc.add(const PlayAudio());
                  });
                }

                if (state.answerStatus == AnswerStatus.correct &&
                    _lastAnswerStatus != AnswerStatus.correct) {
                  final selectedIdx = state.selectedIndex;
                  final optionAudios = state.currentItem.optionAudios;
                  String? correctAudio;
                  if (selectedIdx != null &&
                      selectedIdx < optionAudios.length &&
                      optionAudios[selectedIdx].isNotEmpty) {
                    correctAudio = optionAudios[selectedIdx];
                  }
                  setState(() {
                    _pronunciationAudioUrl = correctAudio;
                    _showCorrectFlamingo = true;
                  });
                }

                if (state.answerStatus == AnswerStatus.wrong &&
                    _lastAnswerStatus != AnswerStatus.wrong) {
                  final bloc =
                      context
                          .read<
                            ListenTheSentenceAndTickTheCorrectPictureBloc
                          >();
                  final selectedIdx = state.selectedIndex;
                  final optionAudios = state.currentItem.optionAudios;
                  Future(() async {
                    await SoundService.playAndWait(
                      'assets/sounds/wrong-answer.mp3',
                    );
                    await Future.delayed(const Duration(milliseconds: 300));
                    if (selectedIdx != null &&
                        selectedIdx < optionAudios.length &&
                        optionAudios[selectedIdx].isNotEmpty) {
                      await SoundService.playUrlAndWait(
                        optionAudios[selectedIdx],
                        timeout: const Duration(seconds: 10),
                      );
                      await Future.delayed(const Duration(milliseconds: 300));
                    }
                    if (mounted) bloc.add(const RetryQuestion());
                  });
                }

                _lastSeenIndex = state.currentIndex;
                _lastAnswerStatus = state.answerStatus;
              },
              builder: (context, state) {
                if (state is ListenTheSentenceAndTickTheCorrectPictureLoading) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (state is ListenTheSentenceAndTickTheCorrectPictureError) {
                  return Center(
                    child: Padding(
                      padding: scaler.p(24, 0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'No questions available',
                            style: TextStyle(
                              fontSize: scaler.f(18),
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF2E2E2E),
                            ),
                          ),
                          SizedBox(height: scaler.h(16)),
                          ElevatedButton(
                            onPressed:
                                () => context
                                    .read<
                                      ListenTheSentenceAndTickTheCorrectPictureBloc
                                    >()
                                    .add(const LoadGame()),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2EABFB),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  scaler.r(24),
                                ),
                              ),
                            ),
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                if (state is! ListenTheSentenceAndTickTheCorrectPictureLoaded) {
                  return const SizedBox.shrink();
                }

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
                      color: const Color(0xFFE6F5FF),
                      borderRadius: BorderRadius.circular(scaler.r(24)),
                      border: Border.all(
                        color: const Color(0xff91D3FD),
                        width: 4,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Color(0xffC2E6FE),
                          blurRadius: 0,
                          offset: const Offset(0, 9),
                        ),
                      ],
                    ),
                    padding: scaler.pa(20),
                    child: Column(
                      children: [
                        _buildChoiceButton(),
                        SizedBox(height: scaler.h(26)),
                        Expanded(
                          child: IgnorePointer(
                            ignoring:
                                showFlamingo && !flamingoAnimationComplete,
                            child: Column(
                              children: List.generate(
                                state.currentItem.options.length.clamp(0, 3),
                                (index) => Expanded(
                                  child: Padding(
                                    padding: EdgeInsets.only(
                                      bottom: scaler.h(32),
                                    ),
                                    child: _buildOptionCard(
                                      context,
                                      index,
                                      state,
                                      hideIndicator:
                                          showFlamingo &&
                                          !flamingoAnimationComplete,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
