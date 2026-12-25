import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mingo_games/web/net_image.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/utils/sound_service.dart';
import 'package:mingo_games/widgets/congrats_overlay.dart';
import 'package:mingo_games/widgets/flamingo_overlay.dart';
import 'package:mingo_games/widgets/custom_close_button.dart';
import 'package:mingo_games/widgets/mixins/flamingo_mix_mode_mixin.dart';
import '../bloc/read_and_match_bloc.dart';
import '../bloc/read_and_match_event.dart';
import '../bloc/read_and_match_state.dart';

class ReadAndMatchScreen extends StatelessWidget {
  const ReadAndMatchScreen({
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
              ReadAndMatchBloc()..add(LoadReadAndMatch(gameData: gameData)),
      child: _ReadAndMatchView(
        gameData: gameData,
        onComplete: onComplete,
        hideAppBar: hideAppBar,
        isVisible: isVisible,
        title: title,
      ),
    );
  }
}

class _ReadAndMatchView extends StatefulWidget {
  const _ReadAndMatchView({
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
  State<_ReadAndMatchView> createState() => _ReadAndMatchViewState();
}

class _ReadAndMatchViewState extends State<_ReadAndMatchView>
    with FlamingoMixModeMixin<_ReadAndMatchView> {
  late ScreenScaler scaler;
  bool _showCongratsOverlay = false;
  bool _hasTriggeredCongrats = false;

  // Edge-overlap drag detection
  final Map<int, GlobalKey> _imageCellKeys = {};
  final Map<int, bool> _imageEdgeHover = {};
  Offset _dragLocalOffset = Offset.zero;
  Size _dragFeedbackSize = Size.zero;

  void _updateEdgeHover(int displayIndex, Offset pointerGlobal) {
    final feedbackTopLeft = pointerGlobal - _dragLocalOffset;
    final feedbackRect = Rect.fromLTWH(
      feedbackTopLeft.dx,
      feedbackTopLeft.dy,
      _dragFeedbackSize.width,
      _dragFeedbackSize.height,
    );

    final imageKey = _imageCellKeys[displayIndex];
    if (imageKey?.currentContext == null) return;
    final imageRb = imageKey!.currentContext!.findRenderObject() as RenderBox?;
    if (imageRb == null || !imageRb.attached) return;

    final imageTopLeft = imageRb.localToGlobal(Offset.zero);
    final imageRect = Rect.fromLTWH(
      imageTopLeft.dx,
      imageTopLeft.dy,
      imageRb.size.width,
      imageRb.size.height,
    );

    final isOverlapping = feedbackRect.overlaps(imageRect);
    if ((_imageEdgeHover[displayIndex] ?? false) != isOverlapping) {
      setState(() {
        _imageEdgeHover[displayIndex] = isOverlapping;
      });
    }
  }

  @override
  bool get isVisible => widget.isVisible;

  @override
  bool get isMixMode => widget.gameData != null;

  @override
  void didUpdateWidget(_ReadAndMatchView oldWidget) {
    super.didUpdateWidget(oldWidget);
    handleVisibilityChange(oldWidget.isVisible, widget.isVisible);
  }

  @override
  void dispose() {
    SoundService.stop();
    super.dispose();
  }

  void _navigateToHome() {
    if (widget.onComplete != null) {
      widget.onComplete!();
    } else {
      Navigator.of(context).pushNamedAndRemoveUntil('/home', (route) => false);
    }
  }

  Widget _buildWordContent(String word, bool isMatched, ScreenScaler scaler) {
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: Transform.translate(
            offset: Offset(scaler.w(5), 0),
            child: ColorFiltered(
              colorFilter: const ColorFilter.mode(
                Color(0xFF3BB1FD),
                BlendMode.srcIn,
              ),
              child: SvgPicture.asset(
                'assets/images/union.svg',
                fit: BoxFit.fill,
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: SvgPicture.asset('assets/images/union.svg', fit: BoxFit.fill),
        ),
        Positioned.fill(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              scaler.w(8),
              scaler.h(8),
              scaler.w(8),
              scaler.h(8),
            ),
            child: Center(
              child: Text(
                word,
                textAlign: TextAlign.center,
                maxLines: 2,
                softWrap: true,
                style: TextStyle(
                  fontSize: scaler.f(28),
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF2E2E2E),
                  height: 1.1,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWordCell(
    int displayIndex,
    ReadAndMatchLoaded state,
    ScreenScaler scaler,
  ) {
    final wordPairIndex = state.shuffledWordIndices[displayIndex];
    final word = state.pairs[wordPairIndex].word;
    final isMatched = state.matchedPairIndices.contains(wordPairIndex);

    final wordContent = _buildWordContent(word, isMatched, scaler);

    // If matched or processing, just show the content (no drag)
    if (isMatched || state.isProcessing) {
      return wordContent;
    }

    return DragTarget<int>(
      onWillAcceptWithDetails: (details) {
        final fromIndex = details.data;
        if (fromIndex == displayIndex) return false;
        final fromPairIndex = state.shuffledWordIndices[fromIndex];
        return !state.matchedPairIndices.contains(fromPairIndex);
      },
      onAcceptWithDetails: (details) {
        context.read<ReadAndMatchBloc>().add(
          SwapWords(
            fromDisplayIndex: details.data,
            toDisplayIndex: displayIndex,
          ),
        );
      },
      builder: (context, candidateData, rejectedData) {
        final isHovering = candidateData.isNotEmpty;

        return LayoutBuilder(
          builder: (context, constraints) {
            return Listener(
              onPointerDown: (event) {
                _dragLocalOffset = event.localPosition;
                _dragFeedbackSize = Size(
                  constraints.maxWidth,
                  constraints.maxHeight,
                );
              },
              child: Draggable<int>(
                data: displayIndex,
                feedback: Material(
                  color: Colors.transparent,
                  child: SizedBox(
                    width: constraints.maxWidth,
                    height: constraints.maxHeight,
                    child: Opacity(opacity: 0.85, child: wordContent),
                  ),
                ),
                childWhenDragging: Opacity(opacity: 0.3, child: wordContent),
                onDragStarted: () {
                  SoundService.play('assets/sounds/trace-sound.mp3');
                },
                onDragUpdate: (details) {
                  _updateEdgeHover(displayIndex, details.globalPosition);
                },
                onDragEnd: (details) {
                  if (!details.wasAccepted &&
                      (_imageEdgeHover[displayIndex] ?? false)) {
                    final currentState = context.read<ReadAndMatchBloc>().state;
                    if (currentState is ReadAndMatchLoaded &&
                        !currentState.isProcessing) {
                      context.read<ReadAndMatchBloc>().add(
                        ConfirmMatch(displayIndex),
                      );
                    }
                  }
                  setState(() {
                    _imageEdgeHover[displayIndex] = false;
                  });
                },
                onDraggableCanceled: (velocity, offset) {
                  setState(() {
                    _imageEdgeHover[displayIndex] = false;
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration:
                      isHovering
                          ? BoxDecoration(
                            borderRadius: BorderRadius.circular(scaler.r(12)),
                            border: Border.all(
                              color: const Color(0xFF2EABFB),
                              width: 2,
                            ),
                          )
                          : null,
                  child: wordContent,
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildImageContent(
    String imagePath,
    bool isMatched,
    ScreenScaler scaler,
  ) {
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: Transform.translate(
            offset: Offset(-scaler.w(5), 0),
            child: ColorFiltered(
              colorFilter: const ColorFilter.mode(
                Color(0xFFFF73B3),
                BlendMode.srcIn,
              ),
              child: SvgPicture.asset(
                'assets/images/subtract.svg',
                fit: BoxFit.fill,
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: SvgPicture.asset(
            'assets/images/subtract.svg',
            fit: BoxFit.fill,
          ),
        ),
        Positioned.fill(
          child: Padding(
            padding: EdgeInsets.all(scaler.s(15)),
            child: Center(child: _buildImage(imagePath)),
          ),
        ),
      ],
    );
  }

  Widget _buildImage(String imagePath) {
    if (imagePath.startsWith('http')) {
      return CachedNetworkImage(
        imageUrl: imagePath,
        fit: BoxFit.contain,
        placeholder:
            (context, url) => Center(
              child: SizedBox(
                width: scaler.s(24),
                height: scaler.s(24),
                child: const CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
        errorWidget:
            (context, url, error) => Center(
              child: Icon(
                Icons.image_outlined,
                size: scaler.s(40),
                color: Colors.grey.shade400,
              ),
            ),
      );
    }
    return Image.asset(
      imagePath,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) {
        return Center(
          child: Icon(
            Icons.image_outlined,
            size: scaler.s(40),
            color: Colors.grey.shade400,
          ),
        );
      },
    );
  }

  Widget _buildImageCell(
    int pairIndex,
    ReadAndMatchLoaded state,
    ScreenScaler scaler,
  ) {
    final imagePath = state.pairs[pairIndex].imagePath;
    final isMatched = state.matchedPairIndices.contains(pairIndex);

    final imageContent = _buildImageContent(imagePath, isMatched, scaler);

    if (isMatched || state.isProcessing) {
      return imageContent;
    }

    _imageCellKeys.putIfAbsent(pairIndex, () => GlobalKey());

    return DragTarget<int>(
      key: _imageCellKeys[pairIndex],
      onWillAcceptWithDetails: (details) {
        // Only accept word from the SAME row
        return details.data == pairIndex;
      },
      onAcceptWithDetails: (details) {
        context.read<ReadAndMatchBloc>().add(ConfirmMatch(pairIndex));
      },
      builder: (context, candidateData, rejectedData) {
        final isHovering =
            candidateData.isNotEmpty || (_imageEdgeHover[pairIndex] ?? false);
        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration:
              isHovering
                  ? BoxDecoration(
                    borderRadius: BorderRadius.circular(scaler.r(12)),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFFF73B3).withValues(alpha: 0.7),
                        blurRadius: scaler.s(12),
                        spreadRadius: scaler.s(2),
                      ),
                    ],
                  )
                  : null,
          child: imageContent,
        );
      },
    );
  }

  Widget _buildMatchedContent(int pairIndex, ReadAndMatchLoaded state) {
    final word = state.pairs[pairIndex].word;
    final imagePath = state.pairs[pairIndex].imagePath;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: Transform.translate(
            offset: Offset(-scaler.w(5), 0),
            child: ColorFiltered(
              colorFilter: const ColorFilter.mode(
                Color(0xFF6DC0B2),
                BlendMode.srcIn,
              ),
              child: SvgPicture.asset(
                'assets/images/combined.svg',
                fit: BoxFit.fill,
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: SvgPicture.asset(
            'assets/images/combined.svg',
            fit: BoxFit.fill,
          ),
        ),
        Positioned.fill(
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    scaler.s(30),
                    scaler.s(10),
                    scaler.s(15),
                    scaler.s(10),
                  ),
                  child: Center(child: _buildImage(imagePath)),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    scaler.w(8),
                    scaler.h(8),
                    scaler.w(20),
                    scaler.h(8),
                  ),
                  child: Center(
                    child: Text(
                      word,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      softWrap: true,
                      style: TextStyle(
                        fontSize: scaler.f(28),
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF2E2E2E),
                        height: 1.1,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMatchRow(int rowIndex, ReadAndMatchLoaded state) {
    final isMatched = state.matchedPairIndices.contains(rowIndex);

    if (isMatched) {
      return Expanded(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: scaler.h(16)),
          child: _buildMatchedContent(rowIndex, state),
        ),
      );
    }

    return Expanded(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: scaler.h(16)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _buildImageCell(rowIndex, state, scaler)),
            SizedBox(width: scaler.w(16)),
            Expanded(child: _buildWordCell(rowIndex, state, scaler)),
          ],
        ),
      ),
    );
  }

  Widget _buildGameBoard(ReadAndMatchLoaded state) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFE3F2FD),
        borderRadius: BorderRadius.circular(scaler.r(20)),
        border: Border.all(width: 4, color: const Color(0xFF91D3FD)),
        boxShadow: [
          BoxShadow(
            color: Color(0xffC2E6FE),
            blurRadius: 0,
            offset: Offset(0, 9),
          ),
        ],
      ),
      padding: EdgeInsets.symmetric(
        horizontal: scaler.w(26),
        vertical: scaler.h(12),
      ),
      child: Column(
        children: List.generate(
          state.pairs.length,
          (index) => _buildMatchRow(index, state),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    scaler = ScreenScaler(context);

    return CongratsOverlay(
      show: _showCongratsOverlay,
      playWinnerSound: false,
      onAnimationComplete: () {
        final bloc = context.read<ReadAndMatchBloc>();
        setState(() {
          _showCongratsOverlay = false;
          _hasTriggeredCongrats = false;
        });
        Future.delayed(const Duration(milliseconds: 500), () {
          if (!mounted) return;
          bloc.add(NextRound());
        });
      },
      child: FlamingoOverlay(
        soundAssetPath: 'assets/sounds/read-and-match.mp3',
        show: showFlamingo,
        onAnimationComplete: handleFlamingoAnimationComplete,
        child: BlocListener<ReadAndMatchBloc, ReadAndMatchState>(
          listener: (context, state) {
            if (state is ReadAndMatchCompleted) {
              _navigateToHome();
              return;
            }
            if (state is ReadAndMatchLoaded) {
              // Show flamingo on first load
              final shouldShowFlamingo = !hasShownFlamingo;
              checkAndShowFlamingoOnLoad(shouldShow: shouldShowFlamingo);

              // Show congrats when all matched and audio done
              if (state.isAllMatched &&
                  !state.isProcessing &&
                  !_hasTriggeredCongrats) {
                _hasTriggeredCongrats = true;
                setState(() {
                  _showCongratsOverlay = true;
                });
              }
            }
          },
          child: BlocBuilder<ReadAndMatchBloc, ReadAndMatchState>(
            builder: (context, state) {
              if (state is ReadAndMatchLoading) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }

              if (state is ReadAndMatchError) {
                return Scaffold(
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
                                  SoundService.stop();
                                  _navigateToHome();
                                },
                              ),
                            ),
                            title: Text(
                              widget.title ?? 'Read and Match',
                              style: TextStyle(
                                fontSize: scaler.f(20),
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF2EABFB),
                              ),
                            ),
                          ),
                  body: Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: scaler.w(24)),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Image.asset(
                            'assets/images/empty-state.png',
                            width: scaler.w(200),
                            height: scaler.h(200),
                          ),
                          SizedBox(height: scaler.h(32)),
                          Text(
                            'No questions available',
                            style: TextStyle(
                              fontSize: scaler.f(18),
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF2E2E2E),
                            ),
                          ),
                          SizedBox(height: scaler.h(32)),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed:
                                  () => context.read<ReadAndMatchBloc>().add(
                                    LoadReadAndMatch(gameData: widget.gameData),
                                  ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF2EABFB),
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    scaler.r(24),
                                  ),
                                ),
                                padding: EdgeInsets.symmetric(
                                  vertical: scaler.h(14),
                                ),
                              ),
                              child: Text(
                                'Retry',
                                style: TextStyle(
                                  fontSize: scaler.f(16),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }

              if (state is! ReadAndMatchLoaded) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }

              return Scaffold(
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
                                SoundService.stop();
                                _navigateToHome();
                              },
                            ),
                          ),
                          title: Text(
                            widget.title ?? 'Read and Match',
                            style: TextStyle(
                              fontSize: scaler.f(20),
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF2EABFB),
                            ),
                          ),
                          iconTheme: const IconThemeData(
                            color: Color(0xFF0098FA),
                          ),
                        ),
                body: SafeArea(
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: scaler.w(16),
                      vertical: scaler.h(16),
                    ),
                    child: _buildGameBoard(state),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
