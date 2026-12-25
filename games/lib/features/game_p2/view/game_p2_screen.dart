import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mingo_games/utils/sound_service.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/widgets/custom_close_button.dart';
import 'package:mingo_games/widgets/flamingo_overlay.dart';
import 'package:mingo_games/widgets/mixins/flamingo_mix_mode_mixin.dart';
import 'package:mingo_games/features/game_p2/bloc/game_p2_bloc.dart';
import 'package:mingo_games/features/game_p2/bloc/game_p2_event.dart';
import 'package:mingo_games/features/game_p2/bloc/game_p2_state.dart';
import 'package:mingo_games/features/game_p2/widgets/game_p2_mystery_box.dart';
import 'package:mingo_games/features/game_p2/view/game_p2_dialog.dart';
import 'package:mingo_games/features/mix_mode/models/mix_mode_score_result.dart';
import 'package:mingo_games/widgets/congrats_overlay.dart';
import 'package:mingo_games/web/net_image.dart';
import 'package:lottie/lottie.dart';

class GameP2Screen extends StatefulWidget {
  const GameP2Screen({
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
  State<GameP2Screen> createState() => _GameP2ScreenState();
}

class _GameP2ScreenState extends State<GameP2Screen>
    with FlamingoMixModeMixin<GameP2Screen> {
  late ScreenScaler scaler;
  LottieComposition? _boxComposition;

  @override
  void initState() {
    super.initState();
    _preloadLottie();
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
  bool _showEndCongrats = false;

  @override
  bool get isVisible => widget.isVisible;

  @override
  bool get isMixMode => widget.gameData != null;

  @override
  void didUpdateWidget(GameP2Screen oldWidget) {
    super.didUpdateWidget(oldWidget);
    handleVisibilityChange(oldWidget.isVisible, widget.isVisible);
    if (oldWidget.isVisible && !widget.isVisible) {
      SoundService.stopAll();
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
        return GameP2Dialog(gameData: item);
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
      GameP2MysteryBox.anyBoxOpening = false; // reset shared static lock
      if (mounted) {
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
      }
    });
  }

  void _onGameComplete() {
    if (_isCompleted) return;
    setState(() {
      _isCompleted = true;
      _showEndCongrats = true;
    });
  }

  void _finishGame() {
    widget.onScoreResult?.call(
      MixModeScoreResult.averageSpeechAttempts(
        _boxScoreResults,
        type: 'game_p2',
      ),
    );
    if (widget.onComplete != null) {
      widget.onComplete!();
    } else {
      if (mounted) {
        Navigator.of(
          context,
          rootNavigator: true,
        ).pushNamedAndRemoveUntil('/home', (route) => false);
      }
    }
  }

  String? _getItemImageUrl(List<Map<String, dynamic>> items, int index) {
    if (index >= items.length) return null;
    final content = items[index]['content'];
    if (content is Map) {
      return content['image']?.toString();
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

    return BlocProvider(
      create:
          (context) => GameP2Bloc()..add(LoadGameP2(gameData: widget.gameData)),
      child: BlocConsumer<GameP2Bloc, GameP2State>(
        listener: (context, state) {
          if (state is GameP2Loaded) {
            final shouldShowFlamingo = !hasShownFlamingo;
            checkAndShowFlamingoOnLoad(shouldShow: shouldShowFlamingo);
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
            child: CongratsOverlay(
              show: _showEndCongrats,
              playWinnerSound: false,
              onAnimationComplete: _finishGame,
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
                            widget.title ?? 'Game P2',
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
                              },
                            ),
                          ),
                        ),
                body: _buildBody(state),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBody(GameP2State state) {
    if (state is GameP2Loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state is GameP2Error) {
      return Center(
        child: Text(
          state.message,
          style: const TextStyle(color: Colors.red, fontSize: 16),
        ),
      );
    }

    if (state is GameP2Loaded) {
      return Stack(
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

          // Darken layer if needed
          Positioned.fill(
            child: AnimatedOpacity(
              opacity: _isBackgroundBlurred ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 500),
              child: Container(color: Colors.black.withValues(alpha: 0.1)),
            ),
          ),

          // Game Content (Boxes)
          SafeArea(
            child: Column(
              children: [
                SizedBox(height: widget.hideAppBar ? 0 : kToolbarHeight),
                Expanded(child: _buildBoxes(state.items)),
              ],
            ),
          ),
        ],
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildBackgroundImage(GameP2Loaded state) {
    final backgroundImage = state.backgroundImage;

    if (backgroundImage == null || backgroundImage.isEmpty) {
      return Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF87CEEB), Color(0xFFE0F6FF)],
          ),
        ),
      );
    }

    return CachedNetworkImage(
      imageUrl: backgroundImage,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      placeholder:
          (context, url) => Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF87CEEB), Color(0xFFE0F6FF)],
              ),
            ),
          ),
      errorWidget:
          (context, url, error) => Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF87CEEB), Color(0xFFE0F6FF)],
              ),
            ),
          ),
    );
  }

  Widget _buildBoxes(List<Map<String, dynamic>> items) {
    if (items.isEmpty) {
      return const Center(
        child: Text(
          'No items available',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w600,
            fontFamily: 'Outfit',
          ),
        ),
      );
    }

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

    return Stack(
      alignment: Alignment.center,
      children: [
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildMysteryBox(items, 0, _box1Key, _box1Visible, 132 * 1.21),
            SizedBox(height: scaler.h(40)),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildMysteryBox(items, 1, _box2Key, _box2Visible, 132 * 1.1),
                SizedBox(width: scaler.w(40)),
                _buildMysteryBox(items, 2, _box3Key, _box3Visible, 132),
              ],
            ),
          ],
        ),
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
    return GameP2MysteryBox(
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

  @override
  void dispose() {
    if (!isMixMode) {
      SoundService.stopAll();
    }
    super.dispose();
  }
}
