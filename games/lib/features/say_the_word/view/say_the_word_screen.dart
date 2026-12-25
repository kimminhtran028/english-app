import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mingo_games/utils/sound_service.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/widgets/custom_close_button.dart';
import 'package:mingo_games/widgets/flamingo_overlay.dart';
import 'package:mingo_games/widgets/mixins/flamingo_mix_mode_mixin.dart';
import 'package:mingo_games/features/say_the_word/bloc/say_the_word_bloc.dart';
import 'package:mingo_games/features/say_the_word/bloc/say_the_word_event.dart';
import 'package:mingo_games/features/say_the_word/bloc/say_the_word_state.dart';
import 'package:mingo_games/features/say_the_word/widgets/mystery_box.dart';
import 'package:mingo_games/features/say_the_word/view/say_the_word_game_dialog.dart';
import 'package:mingo_games/features/mix_mode/models/mix_mode_score_result.dart';
import 'package:mingo_games/web/net_image.dart';
import 'package:lottie/lottie.dart';

class SayTheWordScreen extends StatefulWidget {
  const SayTheWordScreen({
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
  State<SayTheWordScreen> createState() => _SayTheWordScreenState();
}

class _SayTheWordScreenState extends State<SayTheWordScreen>
    with FlamingoMixModeMixin<SayTheWordScreen> {
  late ScreenScaler scaler;
  LottieComposition? _boxComposition;
  late final SayTheWordBloc _bloc;

  @override
  void initState() {
    super.initState();
    _bloc = SayTheWordBloc()..add(LoadSayTheWord(gameData: widget.gameData));
    _preloadLottie();
  }

  @override
  void dispose() {
    _bloc.close();
    super.dispose();
  }

  Future<void> _preloadLottie() async {
    try {
      final comp =
          await AssetLottie('assets/animations/box2_optimized.json').load();
      if (mounted) {
        setState(() {
          _boxComposition = comp;
        });
      }
    } catch (e) {
      debugPrint('Error preloading box2_optimized.json: $e');
    }
  }

  // Visibility states for staggered animation
  bool _isBackgroundBlurred = false;
  bool _box1Visible = false;
  bool _box2Visible = false;
  bool _box3Visible = false;
  bool _box4Visible = false;

  final GlobalKey _box1Key = GlobalKey();
  final GlobalKey _box2Key = GlobalKey();
  final GlobalKey _box3Key = GlobalKey();
  final GlobalKey _box4Key = GlobalKey();

  final Set<int> _completedIndices = {};
  final List<MixModeScoreResult> _boxScoreResults = <MixModeScoreResult>[];
  bool _isCompleted = false;
  bool _isBoxClickLocked = false;

  @override
  bool get isVisible => widget.isVisible;

  @override
  bool get isMixMode => widget.gameData != null;

  @override
  void didUpdateWidget(SayTheWordScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    handleVisibilityChange(oldWidget.isVisible, widget.isVisible);

    if (widget.gameData != oldWidget.gameData) {
      _bloc.add(LoadSayTheWord(gameData: widget.gameData));
    }

    if (widget.isVisible && !oldWidget.isVisible && !_isCompleted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _isCompleted) return;
        // Only start animation if flamingo is NOT showing.
        // If flamingo IS showing, handleFlamingoAnimationComplete will be called later.
        if (!showFlamingo && !_box1Visible) {
          _startStaggeredAnimation();
        }
      });
    }
  }

  void _onFlamingoComplete() {
    handleFlamingoAnimationComplete();
    if (mounted && isVisible && !_isCompleted) {
      _startStaggeredAnimation();
    }
  }

  void _startStaggeredAnimation() async {
    // 1. Blur background immediately
    if (mounted) setState(() => _isBackgroundBlurred = true);

    // 2. Show Box 1 (Top Center)
    await Future.delayed(const Duration(milliseconds: 300));
    if (mounted) setState(() => _box1Visible = true);

    // 3. Show Box 2 (Bottom Left)
    await Future.delayed(const Duration(milliseconds: 300));
    if (mounted) setState(() => _box2Visible = true);

    // 4. Show Box 3 (Bottom Right)
    await Future.delayed(const Duration(milliseconds: 300));
    if (mounted) setState(() => _box3Visible = true);

    // 5. Show Box 4 if present
    await Future.delayed(const Duration(milliseconds: 300));
    if (mounted) setState(() => _box4Visible = true);
  }

  void _showGameDialog(
    BuildContext context,
    Map<String, dynamic> item,
    GlobalKey sourceKey,
    int index,
    int totalItems,
  ) {
    // Lock ALL outside interactions immediately — dialog is the single source of truth
    _isBoxClickLocked = true;

    // Calculate alignment from the source key
    Alignment alignment = Alignment.center;
    final RenderBox? renderBox =
        sourceKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox != null) {
      final size = MediaQuery.of(context).size;
      final position = renderBox.localToGlobal(Offset.zero);
      final center =
          position +
          Offset(renderBox.size.width / 2, renderBox.size.height / 2);

      // Map center (0..w, 0..h) to (-1..1, -1..1)
      final x = (center.dx / size.width) * 2 - 1;
      final y = (center.dy / size.height) * 2 - 1;
      alignment = Alignment(x, y);
    }

    showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierLabel: '',
      barrierColor: Colors.black54,
      pageBuilder: (context, animation, secondaryAnimation) {
        return SayTheWordGameDialog(
          gameData: item,
          isLastItem: _completedIndices.length == totalItems - 1,
        );
      },
      transitionDuration: const Duration(milliseconds: 400),
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        return ScaleTransition(
          scale: CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
          alignment: alignment,
          child: FadeTransition(opacity: animation, child: child),
        );
      },
    ).then((result) {
      // Unlock only after dialog is fully dismissed
      MysteryBox.anyBoxOpening = false; // reset shared static lock
      if (!mounted) return;
      setState(() {
        _isBoxClickLocked = false;
      });
      if (result is MixModeScoreResult) {
        _boxScoreResults.add(result);
        setState(() {
          _completedIndices.add(index);
        });
        if (_completedIndices.length == totalItems) {
          _onGameComplete();
        }
      }
    });
  }

  void _onGameComplete() {
    if (_isCompleted) return;
    setState(() => _isCompleted = true);

    final navigator = Navigator.of(context, rootNavigator: true);

    Future.delayed(const Duration(seconds: 2), () {
      widget.onScoreResult?.call(
        MixModeScoreResult.averageSpeechAttempts(
          _boxScoreResults,
          type: 'speech_box',
        ),
      );
      if (widget.onComplete != null) {
        widget.onComplete!();
      } else {
        if (!mounted) return;
        final state = _bloc.state;
        if (state is SayTheWordLoaded && !state.isLastRound) {
          MysteryBox.anyBoxOpening = false;
          _bloc.add(const NextSayTheWordRound());
          setState(() {
            _completedIndices.clear();
            _boxScoreResults.clear();
            _isCompleted = false;
            _box1Visible = false;
            _box2Visible = false;
            _box3Visible = false;
            _box4Visible = false;
            _isBackgroundBlurred = false;
          });
          _startStaggeredAnimation();
        } else {
          navigator.pushNamedAndRemoveUntil('/home', (route) => false);
        }
      }
    });
  }

  String? _getItemImageUrl(List<Map<String, dynamic>> items, int index) {
    if (index >= items.length) return null;
    final content = items[index]['content'];
    if (content is Map) {
      return content['sample']?.toString();
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    scaler = ScreenScaler(context);

    // If we are in MixMode and already showed flamingo, show everything immediately
    if (isMixMode && hasShownFlamingo && !_isBackgroundBlurred) {
      _isBackgroundBlurred = true;
      _box1Visible = true;
      _box2Visible = true;
      _box3Visible = true;
      _box4Visible = true;
    }

    return BlocProvider.value(
      value: _bloc,
      child: BlocConsumer<SayTheWordBloc, SayTheWordState>(
        listener: (context, state) {
          if (state is SayTheWordLoaded) {
            final shouldShowFlamingo = !hasShownFlamingo;
            checkAndShowFlamingoOnLoad(shouldShow: shouldShowFlamingo);
          } else if (state is SayTheWordCompleted) {
            if (widget.onComplete != null) {
              widget.onComplete!();
            } else if (mounted) {
              Navigator.of(
                context,
                rootNavigator: true,
              ).pushNamedAndRemoveUntil('/home', (route) => false);
            }
          }
        },
        builder: (context, state) {
          if (isMixMode && hasShownFlamingo && !_isBackgroundBlurred) {
            _isBackgroundBlurred = true;
            _box1Visible = true;
            _box2Visible = true;
            _box3Visible = true;
            _box4Visible = true;
          }

          return FlamingoOverlay(
            soundAssetPath: 'assets/sounds/mystery-box-loudly.mp3',
            show: showFlamingo,
            onAnimationComplete: _onFlamingoComplete,
            child: Scaffold(
              extendBodyBehindAppBar: true,
              appBar:
                  widget.hideAppBar
                      ? null
                      : AppBar(
                        backgroundColor: Colors.transparent,
                        elevation: 0,
                        centerTitle: true,
                        title: Text(
                          widget.title ?? 'Say the Word',
                          style: TextStyle(
                            color: const Color(0xFF2EABFB),
                            fontSize: scaler.f(20),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        leading: Padding(
                          padding: EdgeInsets.only(left: scaler.w(16)),
                          child: CustomCloseButton(
                            onPressed: () {
                              SoundService.stop();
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
              body: Stack(
                fit: StackFit.expand,
                children: [
                  // Background with Blur
                  ImageFiltered(
                    imageFilter: ImageFilter.blur(
                      sigmaX: _isBackgroundBlurred ? 10.0 : 0.0,
                      sigmaY: _isBackgroundBlurred ? 10.0 : 0.0,
                    ),
                    child: _buildBackgroundImage(state),
                  ),

                  // Darken layer if needed, or rely on blur
                  Positioned.fill(
                    child: AnimatedOpacity(
                      opacity: _isBackgroundBlurred ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 500),
                      child: Container(
                        color: Colors.black.withValues(alpha: 0.1),
                      ),
                    ),
                  ),

                  // Game Content (Boxes)
                  SafeArea(
                    child: Column(
                      children: [
                        SizedBox(
                          height: widget.hideAppBar ? 0 : kToolbarHeight,
                        ),
                        Expanded(
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Builder(
                                builder: (context) {
                                  // Safely access state items
                                  // Since we are inside BlocConsumer builder, 'state' is available in the scope if I wrap this correctly.
                                  // Actually, the 'state' variable from BlocConsumer builder is available in lines 94-214.
                                  // But I am inside the children list.
                                  // Wait, I am replacing the Column children.

                                  List<Map<String, dynamic>> items = [];
                                  if (state is SayTheWordLoaded) {
                                    items = state.items;
                                  }

                                  return _buildBoxes(items);
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBoxes(List<Map<String, dynamic>> items) {
    final itemCount = items.length > 4 ? 4 : items.length;
    if (itemCount == 4) {
      return SizedBox.expand(
        child: Stack(
          alignment: Alignment.center,
          children: [
            Align(
              alignment: const Alignment(0.08, -0.76),
              child: _buildMysteryBox(items, 0, _box1Key, _box1Visible, 132),
            ),
            Align(
              alignment: const Alignment(-0.68, -0.22),
              child: _buildMysteryBox(
                items,
                1,
                _box2Key,
                _box2Visible,
                132 * 0.86,
              ),
            ),
            Align(
              alignment: const Alignment(0.62, -0.06),
              child: _buildMysteryBox(
                items,
                2,
                _box3Key,
                _box3Visible,
                132 * 0.82,
              ),
            ),
            Align(
              alignment: const Alignment(-0.08, 0.32),
              child: _buildMysteryBox(
                items,
                3,
                _box4Key,
                _box4Visible,
                132 * 1.12,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildMysteryBox(items, 0, _box1Key, _box1Visible, 132 * 1.21),
        SizedBox(height: scaler.h(40)),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildMysteryBox(items, 1, _box2Key, _box2Visible, 132 * 1.1),
            SizedBox(width: scaler.w(80)),
            _buildMysteryBox(items, 2, _box3Key, _box3Visible, 132),
          ],
        ),
        SizedBox(height: scaler.h(30)),
      ],
    );
  }

  Widget _buildMysteryBox(
    List<Map<String, dynamic>> items,
    int index,
    GlobalKey sourceKey,
    bool isVisible,
    double size,
  ) {
    final totalItems = items.length > 4 ? 4 : items.length;
    return MysteryBox(
      key: sourceKey,
      isVisible: isVisible,
      isCompleted: _completedIndices.contains(index),
      isLocked: _isBoxClickLocked,
      onStartOpening: null,
      size: size,
      imageUrl: _getItemImageUrl(items, index),
      composition: _boxComposition,
      onTap: () {
        if (items.length > index && !_completedIndices.contains(index)) {
          _isBoxClickLocked = true;
          _showGameDialog(context, items[index], sourceKey, index, totalItems);
        }
      },
    );
  }

  Widget _buildBackgroundImage(SayTheWordState state) {
    String? backgroundUrl;

    // Extract background URL from state if loaded
    if (state is SayTheWordLoaded) {
      backgroundUrl = state.backgroundImage;
    }

    // If we have a network URL, use CachedNetworkImage with fallback
    if (backgroundUrl != null &&
        (backgroundUrl.startsWith('http://') ||
            backgroundUrl.startsWith('https://'))) {
      return CachedNetworkImage(
        imageUrl: backgroundUrl,
        fit: BoxFit.cover,
        placeholder:
            (context, url) => Image.asset(
              'assets/images/background_EN68.jpg',
              fit: BoxFit.cover,
            ),
        errorWidget:
            (context, url, error) => Image.asset(
              'assets/images/background_EN68.jpg',
              fit: BoxFit.cover,
            ),
      );
    }

    // Default fallback
    return Image.asset('assets/images/background_EN68.jpg', fit: BoxFit.cover);
  }
}
