import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import '../utils/sound_service.dart';

/// The flamingo that walks up from the bottom of the screen to read a game's
/// intro line, then shrinks and walks back down.
///
/// The bird is **not** part of the calling screen's widget tree: it is inserted
/// straight into the root [Overlay], so it paints above everything else. Drawn
/// in place it sat inside `MainScaffold`'s `body`, and `bottomNavigationBar` is
/// a sibling painted after `body` — the nav bar cut the flamingo's legs off.
///
/// A [LayerLink] keeps it pinned to [child]'s own box, so the position is the
/// same as when it was drawn in place; only the paint order changed.
class FlamingoOverlay extends StatefulWidget {
  final Widget child;
  final VoidCallback? onAnimationComplete;
  final bool show;
  final String? soundAssetPath;

  /// How long to wait for [soundAssetPath] before moving on. The default suits
  /// the short one-line prompts every game uses; raise it for a longer clip,
  /// otherwise the flamingo walks off while the voice is still talking.
  final Duration soundTimeout;

  const FlamingoOverlay({
    super.key,
    required this.child,
    this.onAnimationComplete,
    this.show = false,
    this.soundAssetPath,
    this.soundTimeout = const Duration(seconds: 10),
  });

  @override
  State<FlamingoOverlay> createState() => _FlamingoOverlayState();
}

class _FlamingoOverlayState extends State<FlamingoOverlay>
    with TickerProviderStateMixin {
  static const _slideUpDuration = Duration(milliseconds: 800);
  static const _shrinkDuration = Duration(milliseconds: 400);
  static const _slideDownDuration = Duration(milliseconds: 600);

  /// Where the flamingo sits relative to the bottom-right corner of [child].
  /// Mirrors the old `Positioned(right: -40, bottom: -10)`: it hangs slightly
  /// off both edges so the bird looks like it is standing on the screen edge.
  static const Offset _cornerOffset = Offset(40, 10);

  late final AnimationController _enterController;
  late final AnimationController _exitController;

  late final Animation<Offset> _enterSlideAnimation;
  late final Animation<Offset> _exitSlideAnimation;
  late final Animation<double> _exitScaleAnimation;

  /// Anchors the overlay entry to this widget's box instead of the whole
  /// window, so hoisting the bird out of the tree does not move it.
  final LayerLink _link = LayerLink();

  OverlayEntry? _entry;

  /// Whether the flamingo should be on screen. The entry itself is inserted a
  /// frame later, see [_setVisible].
  bool _isVisible = false;
  bool _animating = false;

  @override
  void initState() {
    super.initState();

    _enterController = AnimationController(
      vsync: this,
      duration: _slideUpDuration,
    );
    _enterSlideAnimation = Tween<Offset>(
      begin: const Offset(0, 1.5),
      end: Offset.zero,
    ).chain(CurveTween(curve: Curves.easeOutCubic)).animate(_enterController);

    final shrinkWeight = _shrinkDuration.inMilliseconds.toDouble();
    final slideDownWeight = _slideDownDuration.inMilliseconds.toDouble();

    _exitController = AnimationController(
      vsync: this,
      duration: _shrinkDuration + _slideDownDuration,
    );

    _exitSlideAnimation = TweenSequence<Offset>([
      TweenSequenceItem(
        tween: ConstantTween<Offset>(Offset.zero),
        weight: shrinkWeight,
      ),
      TweenSequenceItem(
        tween: Tween<Offset>(
          begin: Offset.zero,
          end: const Offset(0, 1.5),
        ).chain(CurveTween(curve: Curves.easeInCubic)),
        weight: slideDownWeight,
      ),
    ]).animate(_exitController);

    _exitScaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 1.0,
          end: 0.3,
        ).chain(CurveTween(curve: Curves.easeIn)),
        weight: shrinkWeight,
      ),
      TweenSequenceItem(
        tween: ConstantTween<double>(0.3),
        weight: slideDownWeight,
      ),
    ]).animate(_exitController);

    _exitController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        if (mounted) {
          _animating = false;
          _setVisible(false);
          widget.onAnimationComplete?.call();
        }
      }
    });
  }

  Future<void> _runAnimation() async {
    if (_animating) return;
    _animating = true;

    _setVisible(true);

    await _enterController.forward(from: 0);
    if (!mounted || !_animating) return;

    if (widget.soundAssetPath != null) {
      await SoundService.playAndWait(
        widget.soundAssetPath!,
        timeout: widget.soundTimeout,
      );
    }
    if (!mounted || !_animating) return;

    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted || !_animating) return;

    await _exitController.forward(from: 0);
  }

  /// Stops a run in progress and puts the controllers back to the start.
  void _cancelAnimation() {
    _animating = false;
    _setVisible(false);
    _enterController.reset();
    _exitController.reset();
  }

  /// Shows or hides the flamingo. Only ever called outside the build phase —
  /// see [didUpdateWidget] — so the Overlay can be touched right away.
  void _setVisible(bool value) {
    if (_isVisible == value) return;
    _isVisible = value;
    _syncEntry();
  }

  /// Brings the overlay entry in line with [_isVisible]. Safe to run more than
  /// once per change; extra runs are no-ops.
  void _syncEntry() {
    final bool shouldShow = _isVisible && mounted;

    if (shouldShow && _entry == null) {
      // rootOverlay: the tab shell nests a Navigator per tab, and only the root
      // one sits above `MainScaffold`'s nav bar.
      final OverlayState? overlay = Overlay.maybeOf(context, rootOverlay: true);
      if (overlay == null) return;
      _entry = OverlayEntry(builder: _buildFlamingo);
      overlay.insert(_entry!);
    } else if (!shouldShow && _entry != null) {
      _entry!.remove();
      _entry = null;
    }
  }

  @override
  void didUpdateWidget(FlamingoOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.show == oldWidget.show) return;

    // Nothing here may touch the controllers straight away. This runs mid-build,
    // and the AnimatedBuilder listening to them now lives in the root Overlay —
    // a sibling subtree that has already been built this frame. Marking it dirty
    // from here is exactly the "setState() called during build" the framework
    // rejects; it is only tolerated for descendants of the widget being built.
    // One frame later everything is legal again.
    final bool show = widget.show;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Flipped back and forth within the same frame: the later change queued
      // its own callback, this one is stale.
      if (!mounted || widget.show != show) return;
      if (show) {
        _runAnimation();
      } else {
        _cancelAnimation();
      }
    });
  }

  @override
  void dispose() {
    // Before the controllers go: the entry's builder reads them. Elements are
    // unmounted after the build phase, so removing here is safe.
    _entry?.remove();
    _entry = null;
    _enterController.dispose();
    _exitController.dispose();
    super.dispose();
  }

  Widget _buildFlamingo(BuildContext context) {
    final mediaSize = MediaQuery.of(context).size;
    final flamingoSize = mediaSize.width * 0.5;

    return Positioned(
      // Only to keep the Overlay from forcing full-screen constraints; when the
      // link is live the follower's own position is ignored.
      left: 0,
      top: 0,
      child: CompositedTransformFollower(
        link: _link,
        targetAnchor: Alignment.bottomRight,
        followerAnchor: Alignment.bottomRight,
        offset: _cornerOffset,
        // The host screen may stop painting without being disposed — an
        // IndexedStack tab the user switched away from. No leader, no bird,
        // instead of one left hanging over whatever is on screen now.
        showWhenUnlinked: false,
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: Listenable.merge([_enterController, _exitController]),
            builder: (context, child) {
              return FractionalTranslation(
                translation:
                    _enterSlideAnimation.value + _exitSlideAnimation.value,
                child: Transform.scale(
                  scale: _exitScaleAnimation.value,
                  child: child,
                ),
              );
            },
            child: SizedBox(
              width: flamingoSize,
              height: flamingoSize,
              child: Lottie.asset(
                'assets/animations/flamingo.json',
                repeat: false,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // The Stack is kept even though nothing is stacked in it any more: it is
    // what gave [child] loose constraints, and it is the box the flamingo used
    // to be positioned against. Dropping it would pass tight constraints
    // straight through and shift the layout of every screen using this widget.
    return CompositedTransformTarget(
      link: _link,
      child: Stack(clipBehavior: Clip.none, children: <Widget>[widget.child]),
    );
  }
}
