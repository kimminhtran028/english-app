import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/widgets/flamingo_overlay.dart';
import 'package:mingo_games/utils/sound_service.dart';
import 'package:mingo_games/widgets/mixins/flamingo_mix_mode_mixin.dart';
import 'package:mingo_games/widgets/custom_close_button.dart';
import 'package:mingo_games/core/constants/app_icons.dart';
import 'package:mingo_games/web/net_image.dart';
import 'package:lottie/lottie.dart';
import 'package:mingo_games/widgets/congrats_overlay.dart';

import '../bloc/index.dart';
import '../model/look_listen_write_model.dart';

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

class LookListenWriteScreen extends StatefulWidget {
  const LookListenWriteScreen({
    super.key,
    this.hideAppBar = false,
    this.isVisible = true,
    this.gameData,
    this.onComplete,
    this.title,
  });

  final bool hideAppBar;
  final bool isVisible;
  final Map<String, dynamic>? gameData;
  final VoidCallback? onComplete;
  final String? title;

  @override
  State<LookListenWriteScreen> createState() => _LookListenWriteScreenState();
}

class _LookListenWriteScreenState extends State<LookListenWriteScreen>
    with FlamingoMixModeMixin<LookListenWriteScreen> {
  late ScreenScaler scaler;

  @override
  bool get isVisible => widget.isVisible;

  @override
  bool get isMixMode => widget.gameData != null;

  Future<void> _speakWord(LookListenWriteItem item) async {
    if (item.audio != null && item.audio!.isNotEmpty) {
      await SoundService.playUrlAndWait(item.audio!);
    }
  }

  @override
  void didUpdateWidget(LookListenWriteScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    handleVisibilityChange(oldWidget.isVisible, widget.isVisible);
  }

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
              LookListenWriteBloc(gameData: widget.gameData)
                ..add(LoadLookListenWrite(gameData: widget.gameData)),
      child: _LookListenWriteView(
        hideAppBar: widget.hideAppBar,
        isVisible: widget.isVisible,
        speakWord: _speakWord,
        onComplete: widget.onComplete,
        isMixMode: widget.gameData != null,
        title: widget.title,
      ),
    );
  }
}

class _LookListenWriteView extends StatefulWidget {
  const _LookListenWriteView({
    required this.hideAppBar,
    required this.isVisible,
    required this.speakWord,
    this.onComplete,
    this.isMixMode = false,
    this.title,
  });

  final bool hideAppBar;
  final bool isVisible;
  final Future<void> Function(LookListenWriteItem item) speakWord;
  final VoidCallback? onComplete;
  final bool isMixMode;
  final String? title;

  @override
  State<_LookListenWriteView> createState() => _LookListenWriteViewState();
}

class _LookListenWriteViewState extends State<_LookListenWriteView>
    with FlamingoMixModeMixin<_LookListenWriteView> {
  late ScreenScaler scaler;
  bool _showCongratsOverlay = false;
  bool _shouldMoveToNextAfterCongrats = false;
  String? _pronunciationAudioUrl;

  @override
  bool get isVisible => widget.isVisible;

  @override
  bool get isMixMode => widget.isMixMode;

  @override
  void initState() {
    super.initState();
    // Check initial state after first frame to trigger flamingo if data already loaded
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final bloc = context.read<LookListenWriteBloc>();
      final state = bloc.state;
      if (state is LookListenWriteLoaded) {
        // Mark data as loaded for flamingo mixin
        markDataLoaded();

        // Only trigger flamingo if visible
        if (!widget.isVisible) return;

        final shouldShowFlamingo =
            widget.isMixMode
                ? !hasShownFlamingo
                : (!hasShownFlamingo &&
                    state.currentItemIndex == 0 &&
                    state.answerStatus == AnswerStatus.playing);
        checkAndShowFlamingoOnLoad(shouldShow: shouldShowFlamingo);
      }
    });
  }

  @override
  void didUpdateWidget(_LookListenWriteView oldWidget) {
    super.didUpdateWidget(oldWidget);
    handleVisibilityChange(oldWidget.isVisible, widget.isVisible);
    if (oldWidget.isVisible && !widget.isVisible) {
      SoundService.stopAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    scaler = ScreenScaler(context);
    final isMixModeLocal = widget.isMixMode;

    return CongratsOverlay(
      show: _showCongratsOverlay,
      pronunciationAudioUrl: _pronunciationAudioUrl,
      onAnimationComplete: () async {
        if (mounted) {
          setState(() {
            _showCongratsOverlay = false;
          });

          // If we need to move to next question after congrats
          if (_shouldMoveToNextAfterCongrats) {
            final bloc = context.read<LookListenWriteBloc>();

            await Future.delayed(const Duration(milliseconds: 200));
            if (!mounted) return;

            if (isMixModeLocal) {
              await SoundService.stopAll();
              widget.onComplete?.call();
            } else {
              bloc.add(NextQuestion());
            }

            setState(() {
              _shouldMoveToNextAfterCongrats = false;
            });
          }
        }
      },
      child: FlamingoOverlay(
        soundAssetPath:
            'assets/sounds/look-listen-and-choose-the-correct-letter.mp3',
        show: showFlamingo,
        onAnimationComplete: () {
          handleFlamingoAnimationComplete();

          // After flamingo completes, delay 1s then play phonetic audio
          final bloc = context.read<LookListenWriteBloc>();
          Future.delayed(const Duration(milliseconds: 500)).then((_) {
            if (!mounted || !widget.isVisible) return;

            final state = bloc.state;
            if (state is LookListenWriteLoaded) {
              final audioUrl = state.currentItem.audio;
              if (audioUrl != null && audioUrl.isNotEmpty) {
                widget.speakWord(state.currentItem);
              }
            }
          });
        },
        child: BlocListener<LookListenWriteBloc, LookListenWriteState>(
          listener: (context, state) {
            if (state is LookListenWriteLoaded) {
              markDataLoaded();
              if (widget.isVisible) {
                final shouldShowFlamingo =
                    isMixModeLocal
                        ? !hasShownFlamingo
                        : (!hasShownFlamingo &&
                            state.currentItemIndex == 0 &&
                            state.answerStatus == AnswerStatus.playing);
                checkAndShowFlamingoOnLoad(shouldShow: shouldShowFlamingo);
              }

              if (state.answerStatus == AnswerStatus.correct) {
                if (mounted) {
                  setState(() {
                    _pronunciationAudioUrl = state.currentItem.audio;
                    _showCongratsOverlay = true;
                    _shouldMoveToNextAfterCongrats = true;
                  });
                }
              }
            }
            if (state is LookListenWriteCompleted) {
              if (isMixModeLocal && widget.onComplete != null) {
                // Completion is handled by the sequence above.
              } else {
                Navigator.of(
                  context,
                  rootNavigator: true,
                ).pushNamedAndRemoveUntil('/home', (route) => false);
              }
            }
          },
          child: BlocBuilder<LookListenWriteBloc, LookListenWriteState>(
            builder: (context, state) {
              return Scaffold(
                backgroundColor: Colors.white,
                appBar:
                    widget.hideAppBar
                        ? null
                        : AppBar(
                          centerTitle: true,
                          title: Text(
                            widget.title ?? 'Look, Listen, Write',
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

  Widget _buildBody(BuildContext context, LookListenWriteState state) {
    if (state is LookListenWriteLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state is LookListenWriteError) {
      return Center(child: Text(state.message));
    }
    if (state is! LookListenWriteLoaded) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: scaler.pa(20),
      child: Column(
        children: [Expanded(child: _buildQuestionCard(context, state))],
      ),
    );
  }

  Widget _buildQuestionCard(BuildContext context, LookListenWriteLoaded state) {
    final item = state.currentItem;
    final showResult = state.answerStatus != AnswerStatus.playing;
    final isCorrect = state.answerStatus == AnswerStatus.correct;
    final filledLetter = state.selectedChoice;

    return Container(
      width: double.infinity,
      margin: EdgeInsets.only(top: scaler.s(20)),
      padding: scaler.pa(20),
      decoration: BoxDecoration(
        color: const Color(0xFFE6F5FF),
        borderRadius: BorderRadius.circular(scaler.r(16)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            offset: const Offset(0, 6),
            blurRadius: 16,
          ),
        ],
      ),

      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            children: [
              SizedBox(
                height: scaler.h(180),
                child: Center(
                  child:
                      (item.sample?.isEmpty ?? true)
                          ? const Icon(Icons.image, size: 120)
                          : CachedNetworkImage(
                            imageUrl: item.sample!,
                            fit: BoxFit.contain,
                          ),
                ),
              ),
              SizedBox(height: scaler.h(24)),

              GestureDetector(
                onTap: () => widget.speakWord(item),
                child: Container(
                  width: scaler.w(52),
                  height: scaler.w(52),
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

              SizedBox(height: scaler.h(24)),

              FittedBox(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(item.segments.length, (i) {
                    final seg = item.segments[i];

                    if (seg.isText) {
                      return Padding(
                        padding: EdgeInsets.symmetric(horizontal: scaler.w(4)),
                        child: _buildLetterSlot(
                          letter: seg.value,
                          isEmpty: false,
                        ),
                      );
                    }

                    final showLetter = filledLetter != null;

                    return Padding(
                      padding: EdgeInsets.symmetric(horizontal: scaler.w(4)),
                      child: _buildLetterSlot(
                        letter: filledLetter ?? '',
                        isEmpty: !showLetter,
                        isWrong: showResult && !isCorrect,
                        isCorrect: showResult && isCorrect,
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),

          // SizedBox(
          //   height: scaler.h(50),
          //   child: Center(
          //     child: AnimatedSwitcher(
          //       duration: const Duration(milliseconds: 250),
          //       child: showResult
          //           ? Row(
          //               key: ValueKey(isCorrect),
          //               mainAxisAlignment: MainAxisAlignment.center,
          //               children: [
          //                 Icon(
          //                   isCorrect ? Icons.check_circle : Icons.cancel,
          //                   color: isCorrect ? Colors.green : Colors.red,
          //                   size: scaler.s(45),
          //                 ),
          //                 SizedBox(width: scaler.w(8)),
          //                 Text(
          //                   isCorrect ? 'Correct' : 'Incorrect',
          //                   style: TextStyle(
          //                     fontSize: scaler.f(32),
          //                     fontWeight: FontWeight.w600,
          //                     color: isCorrect ? Colors.green : Colors.red,
          //                   ),
          //                 ),
          //               ],
          //             )
          //           : const SizedBox(),
          //     ),
          //   ),
          // ),
          if (!(showFlamingo && !flamingoAnimationComplete))
            _buildChoiceButtonsGrid(
              context,
              state,
              item,
              showResult,
              isCorrect,
            ),
        ],
      ),
    );
  }

  Widget _buildChoiceButtonsGrid(
    BuildContext context,
    LookListenWriteLoaded state,
    LookListenWriteItem item,
    bool showResult,
    bool isCorrect,
  ) {
    final displayChoices = state.choices.take(2).toList();

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children:
          displayChoices.map((letter) {
            final selected = state.selectedChoice == letter;
            final answersUpper =
                item.answers.map((a) => a.trim()).toSet();

            final showCorrect =
                showResult &&
                answersUpper.contains(letter.trim()) &&
                isCorrect;

            final showWrong = showResult && selected && !isCorrect;

            return Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: scaler.w(8)),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: _buildChoiceButton(
                    letter: letter,
                    selected: selected,
                    isCorrect: showCorrect,
                    isWrong: showWrong,
                    answerStatus: state.answerStatus,
                    onTap:
                        () => context.read<LookListenWriteBloc>().add(
                          SelectChoice(letter),
                        ),
                  ),
                ),
              ),
            );
          }).toList(),
    );
  }

  Widget _buildLetterSlot({
    required String letter,
    required bool isEmpty,
    bool isWrong = false,
    bool isCorrect = false,
  }) {
    final width = scaler.w(78);
    final height = scaler.h(78);
    Color borderColor = const Color(0xFF0086EC);
    if (isWrong) borderColor = Colors.red;
    if (isCorrect) borderColor = const Color(0xFF0086EC);

    if (isEmpty) {
      return Container(
        width: width,
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(scaler.r(24)),
          color: Colors.white.withOpacity(0.5),
        ),
        child: CustomPaint(
          size: Size(width, height),
          painter: _DashedRRectPainter(
            color: const Color(0xFF0086EC),
            strokeWidth: 1.5,
            borderRadius: scaler.r(24),
            dashWidth: 3.0,
            dashSpace: 2.0,
          ),
        ),
      );
    }

    return Container(
      width: width,
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(scaler.r(24)),
        color:
            isWrong
                ? Colors.white
                : (isCorrect
                        ? const Color(0xFF2EABFB).withOpacity(0.15)
                        : const Color(0xFF2EABFB))
                    .withOpacity(0.8),
        border: Border.all(
          color: borderColor,
          width: isWrong || isCorrect ? 1.5 : 1.5,
        ),
        boxShadow: [
          if (isWrong)
            BoxShadow(
              color: const Color(0xFFEC4A46),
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
      child: Text(
        letter,
        style: TextStyle(
          fontSize: scaler.f(40),
          fontWeight: FontWeight.bold,
          color:
              isWrong
                  ? Colors.red
                  : (isCorrect ? const Color(0xFFFFFFFF) : Colors.white),
        ),
      ),
    );
  }

  Widget _buildChoiceButton({
    required String letter,
    required bool selected,
    required bool isCorrect,
    required bool isWrong,
    required AnswerStatus answerStatus,
    required VoidCallback onTap,
  }) {
    final enabled = answerStatus == AnswerStatus.playing;
    final hasFeedback = selected || isCorrect || isWrong;
    Color borderColor = const Color(0xFF0086EC);
    if (isWrong) borderColor = Colors.red;
    if (isCorrect) borderColor = const Color(0xFF22C55E);
    final radius = scaler.r(34);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(radius),
        child: Container(
          width: double.infinity,
          height: double.infinity,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color:
                  hasFeedback
                      ? borderColor
                      : const Color(0xFF0086EC).withOpacity(0.3),
              width: hasFeedback ? 3.0 : 2.0,
            ),
            boxShadow: [
              BoxShadow(
                color:
                    isCorrect
                        ? const Color(0xFF22C55E).withOpacity(0.4)
                        : (isWrong
                            ? Colors.red.withOpacity(0.15)
                            : Colors.black.withOpacity(0.05)),
                blurRadius: isCorrect || isWrong ? 12 : 6,
                offset: const Offset(0, 2),
                spreadRadius: isCorrect ? 1 : 0,
              ),
            ],
          ),
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Text(
                letter,
                style: TextStyle(
                  height: -0.2,
                  fontSize: scaler.f(88),
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0086EC).withOpacity(1),
                ),
              ),
              if (isCorrect)
                Positioned(
                  // left: scaler.s(-20),
                  // right: scaler.s(-20),
                  // top: scaler.s(-20),
                  // bottom: scaler.s(-20),
                  child: IgnorePointer(
                    child: Lottie.asset(
                      'assets/animations/correct.json',
                      key: const ValueKey('choice-correct-lottie'),
                      repeat: true,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
