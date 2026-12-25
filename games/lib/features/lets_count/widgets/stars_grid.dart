import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:mingo_games/web/net_image.dart';
import 'package:mingo_games/utils/screen_scaler.dart';

class StarsGrid extends StatefulWidget {
  final int count;
  final String imagePath;
  final bool shouldAutoPlay;
  final VoidCallback? onAnimationComplete;

  const StarsGrid({
    super.key,
    required this.count,
    required this.imagePath,
    this.shouldAutoPlay = true,
    this.onAnimationComplete,
  });

  @override
  State<StarsGrid> createState() => _StarsGridState();
}

class _StarsGridState extends State<StarsGrid> {
  static const _scaleDuration = Duration(milliseconds: 620);
  static const _fadeDuration = Duration(milliseconds: 420);
  static const _staggerDelay = Duration(milliseconds: 120);
  static const _postSoundDelay = Duration(milliseconds: 40);
  static const _soundTimeout = Duration(milliseconds: 50);
  static const _initialScale = 0.0;
  static const _revealSoundAsset = 'sounds/drop-answer.mp3';

  late List<bool> _visibleStars;
  late final AudioPlayer _revealPlayer;
  late final Future<void> _audioReady;
  bool _hasPlayedAnimation = false;

  int get _displayCount => widget.count.clamp(1, 9);

  @override
  void initState() {
    super.initState();
    _revealPlayer = AudioPlayer();
    _audioReady = _configureRevealPlayer();
    _initialiseAnimations();

    if (widget.shouldAutoPlay) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _playSequentialAnimations(),
      );
    }
  }

  @override
  void didUpdateWidget(covariant StarsGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.count != widget.count ||
        oldWidget.imagePath != widget.imagePath) {
      _initialiseAnimations();
      _hasPlayedAnimation = false;
      if (widget.shouldAutoPlay) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _playSequentialAnimations(),
        );
      }
    }

    // Trigger animation when shouldAutoPlay changes from false to true
    if (!oldWidget.shouldAutoPlay &&
        widget.shouldAutoPlay &&
        !_hasPlayedAnimation) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _playSequentialAnimations(),
      );
    }
  }

  void _initialiseAnimations() {
    _visibleStars = List<bool>.filled(_displayCount, false);
  }

  Future<void> _configureRevealPlayer() async {
    await _revealPlayer.setPlayerMode(PlayerMode.lowLatency);
    await _revealPlayer.setReleaseMode(ReleaseMode.stop);
  }

  Future<void> _playRevealSound() async {
    StreamSubscription<void>? completionSub;
    try {
      await _audioReady;
      final completer = Completer<void>();
      completionSub = _revealPlayer.onPlayerComplete.listen((_) {
        if (!completer.isCompleted) {
          completer.complete();
        }
      });
      await _revealPlayer.stop();
      await _revealPlayer.play(AssetSource(_revealSoundAsset));
      await completer.future.timeout(_soundTimeout);
    } catch (_) {
      await Future.delayed(_soundTimeout);
    } finally {
      await completionSub?.cancel();
    }
  }

  Future<void> _playSequentialAnimations() async {
    if (_hasPlayedAnimation) return;
    if (!widget.shouldAutoPlay) return;
    _hasPlayedAnimation = true;

    for (var i = 0; i < _visibleStars.length; i++) {
      if (!mounted) return;
      if (!widget.shouldAutoPlay) return;
      setState(() => _visibleStars[i] = true);
      await _playRevealSound();
      if (!mounted) return;
      await Future.delayed(_staggerDelay + _postSoundDelay);
    }
    
    // Notify that animation is complete
    if (mounted && widget.onAnimationComplete != null) {
      widget.onAnimationComplete!();
    }
  }

  /// Calculate grid columns based on count
  /// 9 items = 3x3 grid
  /// 6 items = 3x2 grid
  /// 4-5 items = 2 columns
  int _calculateColumns() {
    if (_displayCount >= 7) return 3;
    if (_displayCount >= 4) return 2;
    return 1;
  }

  /// Calculate size based on count: fewer items = larger size
  /// Custom mapping keeps 7-9 items a bit larger for clarity.
  double _calculateSize(ScreenScaler scaler) {
    const sizeMap = <int, double>{
      1: 130,
      2: 120,
      3: 110,
      4: 105,
      5: 100,
      6: 95,
      7: 92,
      8: 88,
      9: 84,
    };

    final baseSize = sizeMap[_displayCount] ?? 84;
    return scaler.w(baseSize);
  }

  @override
  Widget build(BuildContext context) {
    final scaler = ScreenScaler(context);
    final starSize = _calculateSize(scaler);
    final columns = _calculateColumns();
    final isGridLayout = _displayCount >= 6;
    final crossSpacing = scaler.w(18);
    final mainSpacing = scaler.h(18);

    if (isGridLayout) {
      // Use GridView for 6+ items
      final gridWidth = (columns * starSize) + ((columns - 1) * crossSpacing);

      return Align(
        alignment: Alignment.center,
        child: SizedBox(
          width: gridWidth,
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: crossSpacing,
              mainAxisSpacing: mainSpacing,
            ),
            itemCount: _displayCount,
            itemBuilder: (context, index) {
              final isVisible =
                  index < _visibleStars.length && _visibleStars[index];

              return _buildAnimatedStar(isVisible, starSize);
            },
          ),
        ),
      );
    }

    // Use Wrap for 4-5 items
    return Align(
      alignment: Alignment.center,
      child: Wrap(
        spacing: scaler.w(20),
        runSpacing: scaler.h(20),
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: List.generate(_displayCount, (index) {
          final isVisible =
              index < _visibleStars.length && _visibleStars[index];
          return _buildAnimatedStar(isVisible, starSize);
        }),
      ),
    );
  }

  Widget _buildAnimatedStar(bool isVisible, double starSize) {
    return AnimatedOpacity(
      duration: _fadeDuration,
      curve: Curves.easeOut,
      opacity: isVisible ? 1 : 0,
      child: AnimatedScale(
        duration: _scaleDuration,
        curve: Curves.elasticOut,
        scale: isVisible ? 1.0 : _initialScale,
        child: _buildImage(starSize),
      ),
    );
  }

  Widget _buildImage(double starSize) {
    final imagePath = widget.imagePath.trim();
    if (imagePath.isEmpty) {
      return Icon(Icons.star, size: starSize, color: const Color(0xFF2196F3));
    }

    final normalizedPath = imagePath.toLowerCase();
    final isNetworkImage = normalizedPath.startsWith('http');
    if (isNetworkImage) {
      return CachedNetworkImage(
        imageUrl: imagePath,
        width: starSize,
        height: starSize,
        fit: BoxFit.contain,
        placeholder:
            (context, url) => SizedBox(width: starSize, height: starSize),
        errorWidget:
            (context, url, error) => Icon(
              Icons.star,
              size: starSize,
              color: const Color(0xFF2196F3),
            ),
      );
    }

    return Image.asset(
      imagePath,
      width: starSize,
      height: starSize,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) {
        return Icon(Icons.star, size: starSize, color: const Color(0xFF2196F3));
      },
    );
  }

  @override
  void dispose() {
    _revealPlayer.dispose();
    super.dispose();
  }
}
