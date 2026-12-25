import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mingo_games/web/net_image.dart';
import 'package:mingo_games/core/constants/app_icons.dart';

import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/utils/sound_service.dart';
import 'package:mingo_games/widgets/flamingo_overlay.dart';
import 'package:mingo_games/widgets/congrats_overlay.dart';
import 'package:mingo_games/widgets/custom_close_button.dart';
import 'package:mingo_games/widgets/mixins/flamingo_mix_mode_mixin.dart';

import '../bloc/listen_and_tick_or_cross_bloc.dart';
import '../bloc/listen_and_tick_or_cross_event.dart';
import '../bloc/listen_and_tick_or_cross_state.dart';
import '../model/listen_and_tick_or_cross_model.dart';

class ListenAndTickOrCrossScreen extends StatelessWidget {
  const ListenAndTickOrCrossScreen({
    super.key,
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
  Widget build(BuildContext context) {
    return BlocProvider(
      create:
          (context) =>
              ListenAndTickOrCrossBloc(gameData: gameData)..add(LoadGame()),
      child: _ListenAndTickOrCrossView(
        gameData: gameData,
        onComplete: onComplete,
        hideAppBar: hideAppBar,
        isVisible: isVisible,
        title: title,
      ),
    );
  }
}

class _ListenAndTickOrCrossView extends StatefulWidget {
  const _ListenAndTickOrCrossView({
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
  State<_ListenAndTickOrCrossView> createState() =>
      _ListenAndTickOrCrossViewState();
}

class _ListenAndTickOrCrossViewState extends State<_ListenAndTickOrCrossView>
    with FlamingoMixModeMixin<_ListenAndTickOrCrossView> {
  late ScreenScaler scaler;
  bool _showCongratsOverlay = false;
  bool _audioButtonPressed = false;
  String? _pronunciationAudioUrl;

  @override
  bool get isVisible => widget.isVisible;

  @override
  bool get isMixMode => widget.gameData != null;

  @override
  void didUpdateWidget(_ListenAndTickOrCrossView oldWidget) {
    super.didUpdateWidget(oldWidget);
    handleVisibilityChange(oldWidget.isVisible, widget.isVisible);
    if (oldWidget.isVisible && !widget.isVisible) {
      SoundService.stopAll();
    }

    if (!oldWidget.isVisible && widget.isVisible && hasShownFlamingo) {
      Future.delayed(const Duration(milliseconds: 300), () {
        if (!mounted) return;
        context.read<ListenAndTickOrCrossBloc>().add(PlayAudio());
      });
    }
  }

  @override
  void dispose() {
    SoundService.stopAll();
    super.dispose();
  }

  void _onFlamingoComplete() {
    handleFlamingoAnimationComplete();
    Future.delayed(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<ListenAndTickOrCrossBloc>().add(PlayAudio());
    });
  }

  void _onPlayAudio() {
    HapticFeedback.lightImpact();
    context.read<ListenAndTickOrCrossBloc>().add(PlayAudio());
  }

  void _onAnswer(bool answer) {
    HapticFeedback.lightImpact();
    context.read<ListenAndTickOrCrossBloc>().add(SubmitAnswer(answer));
  }

  Widget _buildAudioButton() {
    return GestureDetector(
      onTap: _onPlayAudio,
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
                color: Colors.black.withValues(alpha: 0.1),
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

  Widget _buildImage(String imageUrl) {
    return CachedNetworkImage(
      imageUrl: imageUrl,
      width: scaler.w(300),
      height: scaler.w(300),
      fit: BoxFit.contain,
      placeholder:
          (context, url) => SizedBox(
            width: scaler.w(300),
            height: scaler.w(300),
            child: const Center(child: CircularProgressIndicator()),
          ),
      errorWidget:
          (context, url, error) =>
              const Icon(Icons.error, color: Colors.orange, size: 48),
    );
  }

  Widget _buildAnswerButton({
    required String svgAsset,
    required bool value,
    required AnswerStatus answerStatus,
    required bool? userAnswer,
  }) {
    final isDisabled = answerStatus != AnswerStatus.none;
    final isSelected = userAnswer == value;
    final isCorrectAnswer = answerStatus == AnswerStatus.correct && isSelected;
    final isWrongAnswer = answerStatus == AnswerStatus.wrong && isSelected;

    Color borderColor = const Color(0xFFE5E7EB);
    if (isCorrectAnswer) {
      borderColor = const Color(0xFF3DC485);
    } else if (isWrongAnswer) {
      borderColor = const Color(0xFFE05348);
    }

    return GestureDetector(
      onTap: isDisabled ? null : () => _onAnswer(value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: scaler.w(140),
        height: scaler.w(120),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(scaler.r(16)),
          border: Border.all(color: borderColor, width: isSelected ? 3 : 1.5),
          boxShadow: [
            BoxShadow(
              color: Color(0xffC2E6FE),
              blurRadius: 0,
              offset: const Offset(0, -9),
            ),
          ],
        ),
        child: Center(
          child: AnimatedScale(
            scale: isSelected ? 1.1 : 1.0,
            duration: const Duration(milliseconds: 200),
            child: SvgPicture.asset(
              svgAsset,
              width: scaler.s(50),
              height: scaler.s(50),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    scaler = ScreenScaler(context);
    final isMixMode = widget.gameData != null;

    return CongratsOverlay(
      show: _showCongratsOverlay,
      pronunciationAudioUrl: _pronunciationAudioUrl,
      onAnimationComplete: () {
        setState(() {
          _showCongratsOverlay = false;
        });
        final bloc = context.read<ListenAndTickOrCrossBloc>();
        if (widget.onComplete != null) {
          widget.onComplete!();
        } else {
          bloc.add(NextQuestion());
        }
      },
      child: FlamingoOverlay(
        soundAssetPath: 'assets/sounds/listen-and-tick-or-cross.mp3',
        show: showFlamingo,
        onAnimationComplete: _onFlamingoComplete,
        child: Scaffold(
          backgroundColor: Colors.white,
          appBar:
              widget.hideAppBar
                  ? null
                  : AppBar(
                    backgroundColor: Colors.white,
                    elevation: 0,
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
                      widget.title ?? 'Listen and Tick or Cross',
                      style: TextStyle(
                        fontSize: scaler.f(20),
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF2EABFB),
                      ),
                    ),
                    iconTheme: const IconThemeData(color: Color(0xFF2E2E2E)),
                  ),
          body: SafeArea(
            child: BlocConsumer<
              ListenAndTickOrCrossBloc,
              ListenAndTickOrCrossState
            >(
              listener: (context, state) {
                if (state is ListenAndTickOrCrossCompleted) {
                  if (widget.onComplete != null) {
                    widget.onComplete!();
                  } else {
                    Navigator.of(
                      context,
                    ).pushNamedAndRemoveUntil('/home', (route) => false);
                  }
                }

                if (state is ListenAndTickOrCrossLoaded) {
                  final shouldShowFlamingo =
                      isMixMode
                          ? !hasShownFlamingo
                          : (!hasShownFlamingo &&
                              state.currentIndex == 0 &&
                              state.answerStatus == AnswerStatus.none);

                  checkAndShowFlamingoOnLoad(shouldShow: shouldShowFlamingo);

                  if (state.answerStatus == AnswerStatus.correct) {
                    setState(() {
                      _pronunciationAudioUrl =
                          state.currentItem.answer
                              ? state.currentItem.audio
                              : null;
                      _showCongratsOverlay = true;
                    });
                  }
                }
              },
              builder: (context, state) {
                if (state is ListenAndTickOrCrossLoading ||
                    state is ListenAndTickOrCrossInitial) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (state is ListenAndTickOrCrossError) {
                  return Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: scaler.w(24)),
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
                                    .read<ListenAndTickOrCrossBloc>()
                                    .add(LoadGame()),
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

                if (state is! ListenAndTickOrCrossLoaded) {
                  return const SizedBox.shrink();
                }

                final item = state.currentItem;

                return Padding(
                  padding: EdgeInsets.fromLTRB(
                    scaler.w(16),
                    scaler.h(8),
                    scaler.w(16),
                    scaler.h(16),
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        child: Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: const Color(0xFFE6F5FF),
                            borderRadius: BorderRadius.circular(scaler.r(24)),
                            border: Border.all(
                              color: Color(0xff91D3FD),
                              width: 4,
                            ),
                          ),
                          child: Padding(
                            padding: scaler.pa(20),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                _buildAudioButton(),
                                _buildImage(item.sample),
                                IgnorePointer(
                                  ignoring:
                                      showFlamingo &&
                                      !flamingoAnimationComplete,
                                  child: AnimatedOpacity(
                                    opacity:
                                        showFlamingo &&
                                                !flamingoAnimationComplete
                                            ? 0.0
                                            : 1.0,
                                    duration: const Duration(milliseconds: 300),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        _buildAnswerButton(
                                          svgAsset:
                                              'assets/images/button-check.svg',
                                          value: true,
                                          answerStatus: state.answerStatus,
                                          userAnswer: state.userAnswer,
                                        ),
                                        SizedBox(width: scaler.w(24)),
                                        _buildAnswerButton(
                                          svgAsset:
                                              'assets/images/button-x.svg',
                                          value: false,
                                          answerStatus: state.answerStatus,
                                          userAnswer: state.userAnswer,
                                        ),
                                      ],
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
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
