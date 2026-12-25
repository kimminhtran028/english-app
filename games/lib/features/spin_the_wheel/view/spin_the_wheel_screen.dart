import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:lottie/lottie.dart';
import 'package:vibration/vibration.dart';

import 'package:mingo_games/core/constants/game_constants.dart';
import 'package:mingo_games/features/mix_mode/models/mix_mode_models.dart';
import 'package:mingo_games/features/mix_mode/models/mix_mode_score_result.dart';
import 'package:mingo_games/features/mix_mode/widgets/mix_mode_game_widget_factory.dart';
import 'package:mingo_games/features/spin_the_wheel/data/spin_the_wheel_data.dart';
import 'package:mingo_games/features/spin_the_wheel/model/spin_wheel_item.dart';
import 'package:mingo_games/features/spin_the_wheel/widgets/spin_wheel_painter.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/utils/sound_service.dart';
import 'package:mingo_games/widgets/custom_close_button.dart';
import 'package:mingo_games/widgets/flamingo_overlay.dart';
import 'package:mingo_games/widgets/mixins/flamingo_mix_mode_mixin.dart';

/// Spin the Wheel: the wheel is divided equally between the remaining speak
/// games. Spinning lands one game at the top (under the flamingo + arrow),
/// celebrates it, then opens that game. Played games are removed and the
/// wheel re-divides until no game is left.
class SpinTheWheelScreen extends StatefulWidget {
  const SpinTheWheelScreen({
    super.key,
    this.gameData,
    this.onComplete,
    this.onScoreResult,
    this.hideAppBar = false,
    this.isVisible = true,
    this.title,
  });

  /// Mix-mode segment metadata; null when opened standalone.
  final Map<String, dynamic>? gameData;

  /// Mix mode advances to the next segment through this.
  final VoidCallback? onComplete;

  /// Mix mode records the wheel's score through this. The wheel reports ONE
  /// aggregated result (the average of the sub-games it opened) when it
  /// finishes, so the whole wheel is saved under its single gameItemId.
  /// Null when opened standalone (no score to persist).
  final ValueChanged<MixModeScoreResult>? onScoreResult;

  final bool hideAppBar;
  final bool isVisible;
  final String? title;

  @override
  State<SpinTheWheelScreen> createState() => _SpinTheWheelScreenState();
}

class _SpinTheWheelScreenState extends State<SpinTheWheelScreen>
    with TickerProviderStateMixin, FlamingoMixModeMixin<SpinTheWheelScreen> {
  static const Color _accentBlue = Color(0xFF2EABFB);
  static const Color _bgBlue = Color(0xFFE6F5FF);
  static const int _orbitIconCount = 7;
  static const String _introSoundPath =
      'assets/sounds/spin-the-wheel-to-answer-the-question.mp3';

  @override
  bool get isVisible => widget.isVisible;

  @override
  bool get isMixMode => widget.gameData != null;

  final math.Random _random = math.Random();

  List<SpinWheelItem> _items = [];
  bool _loading = true;

  /// The wheel's own name from the backend game list, used when the route
  /// passed no title.
  String? _dbTitle;
  bool _busy = false;
  bool _isSpinning = false;
  bool _showCongrats = false;

  /// One score per sub-game the wheel opened. Aggregated into a single result
  /// (the wheel's total) and reported through [widget.onScoreResult] when the
  /// last segment is played.
  final List<MixModeScoreResult> _subGameScores = <MixModeScoreResult>[];

  /// Current wheel rotation in radians (clockwise).
  double _rotation = 0;
  int? _winnerIndex;

  /// Route of the game currently opened from the wheel.
  Route<dynamic>? _activeGameRoute;

  late final AnimationController _spinController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4200),
  );

  late final AnimationController _buttonController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );
  late final Animation<double> _buttonScale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: 0.82,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 35,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 0.82,
        end: 1.1,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 40,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 1.1,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeIn)),
      weight: 25,
    ),
  ]).animate(_buttonController);

  late final AnimationController _winnerController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 750),
  );
  late final Animation<double> _winnerProgress = CurvedAnimation(
    parent: _winnerController,
    curve: Curves.easeIn,
  );

  /// Moves the winning number badge from its slice into the wheel center
  /// (where the SPIN button hides) before the color flood starts.
  late final AnimationController _badgeController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 550),
  );
  late final Animation<double> _badgeProgress = CurvedAnimation(
    parent: _badgeController,
    curve: Curves.easeInOut,
  );

  /// Fast own-axis rotation of the decorative icons around the wheel.
  late final AnimationController _iconSpinController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );

  /// Slower breathing pulse of the decorative icons.
  late final AnimationController _iconPulseController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  @override
  void didUpdateWidget(SpinTheWheelScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // In mix mode this screen can become visible after data has loaded; play
    // the intro then instead of on load.
    handleVisibilityChange(oldWidget.isVisible, widget.isVisible);
  }

  /// Shows the flamingo intro (once) after the wheel data is ready.
  void _maybeShowIntro() {
    if (_loading || _items.isEmpty) return;
    checkAndShowFlamingoOnLoad(shouldShow: !hasShownFlamingo);
  }

  @override
  void dispose() {
    // Leaving mid-spin must not keep the looping wheel sound playing.
    unawaited(SoundService.stopLoop());
    _spinController.dispose();
    _buttonController.dispose();
    _winnerController.dispose();
    _badgeController.dispose();
    _iconSpinController.dispose();
    _iconPulseController.dispose();
    super.dispose();
  }

  Future<void> _loadItems() async {
    // Both paths (standalone API fetch + mix-mode metadata) are unified inside
    // fetchItems, which reads the per-object subGameId to route each segment.
    final results = await Future.wait<Object>([
      SpinTheWheelData.fetchItems(gameData: widget.gameData),
      SpinTheWheelData.gameNames(),
    ]);
    if (!mounted) return;
    final items = results[0] as List<SpinWheelItem>;
    final names = results[1] as Map<int, String>;
    setState(() {
      _dbTitle = names[GameRegistry.spinTheWheel.id];
      _items = List.of(items);
      _loading = false;
    });
    markDataLoaded();
    _maybeShowIntro();
  }

  Future<void> _onSpinPressed() async {
    if (_busy || _loading || _items.isEmpty || !widget.isVisible) return;
    // Let the intro finish before the wheel can be spun.
    if (showFlamingo) return;
    _busy = true;

    unawaited(SoundService.playUi('assets/sounds/click.mp3'));
    unawaited(HapticFeedback.selectionClick());
    await _buttonController.forward(from: 0);
    await _spin();
  }

  /// With only one game left there is nothing to spin for: the last item sits
  /// in the wheel center (in place of SPIN) and a single tap opens it directly.
  Future<void> _playLastItem() async {
    if (_busy || _loading || _items.isEmpty || !widget.isVisible) return;
    if (showFlamingo) return;
    _busy = true;

    unawaited(SoundService.playUi('assets/sounds/click.mp3'));
    unawaited(HapticFeedback.selectionClick());
    await _buttonController.forward(from: 0);
    if (!mounted) return;

    final item = _items.first;
    await _openGame(item);
    if (!mounted) return;
    _removePlayedItem(0);
  }

  Future<void> _spin() async {
    final winner = _random.nextInt(_items.length);
    final sweep = 2 * math.pi / _items.length;

    // Land the winning segment's center on the arrow at 12 o'clock: the
    // painter draws segment i's center at (i + 0.5) * sweep past the top, so
    // the final rotation must cancel that offset (mod 2π) plus full turns.
    final current = _rotation % (2 * math.pi);
    var delta = (-(winner + 0.5) * sweep - current) % (2 * math.pi);
    if (delta < 0) delta += 2 * math.pi;
    final turns = 4 + _random.nextInt(3);
    final target = _rotation + turns * 2 * math.pi + delta;

    final animation = Tween<double>(begin: _rotation, end: target).animate(
      CurvedAnimation(parent: _spinController, curve: Curves.easeOutQuart),
    );
    void tick() => setState(() => _rotation = animation.value);
    animation.addListener(tick);

    setState(() => _isSpinning = true);
    _iconSpinController.repeat();
    _iconPulseController.repeat();
    // Start the sound 300ms into the spin; loop in case the spin outlasts
    // the clip, and cut it on landing.
    unawaited(
      Future.delayed(const Duration(milliseconds: 300), () {
        if (!mounted || !_isSpinning) return;
        SoundService.playLoop('assets/sounds/spinning-wheel.mp3');
      }),
    );

    await _spinController.forward(from: 0);
    animation.removeListener(tick);

    unawaited(SoundService.stopLoop());
    _iconSpinController.stop();
    _iconPulseController.stop();
    if (!mounted) return;
    setState(() => _isSpinning = false);

    await _onLanded(winner);
  }

  Future<void> _onLanded(int winner) async {
    unawaited(_vibrate());
    unawaited(SoundService.play('assets/sounds/correct.mp3'));

    setState(() => _winnerIndex = winner);
    await _badgeController.forward(from: 0);
    await _winnerController.forward(from: 0);
    await Future.delayed(const Duration(milliseconds: 400));
    if (!mounted) return;

    final item = _items[winner];
    await _openGame(item);
    if (!mounted) return;
    _removePlayedItem(winner);
  }

  /// Opens the landed game on top of the wheel. The game receives
  /// [_returnToWheel] as onComplete, so finishing it pops back here for the
  /// next spin instead of the games' default navigation to '/home'.
  Future<void> _openGame(SpinWheelItem item) async {
    final screen = _buildGameScreen(item);
    // Segments the registry cannot build are dropped in SpinTheWheelData, so
    // this only guards a segment that carries no data at all. Opening it by
    // name would start the game standalone (its own full data set, no
    // onComplete) and it would never come back to the wheel.
    if (screen == null) return;

    final route = PageRouteBuilder(
      pageBuilder: (context, animation, secondaryAnimation) => screen,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        const begin = Offset(1.0, 0.0);
        const end = Offset.zero;
        const curve = Curves.easeInOutCubic;
        final tween = Tween(
          begin: begin,
          end: end,
        ).chain(CurveTween(curve: curve));
        return SlideTransition(
          position: animation.drive(tween),
          child: FadeTransition(opacity: animation, child: child),
        );
      },
      transitionDuration: const Duration(milliseconds: 500),
      settings: RouteSettings(name: item.route),
    );
    _activeGameRoute = route;
    await Navigator.of(context, rootNavigator: true).push(route);
    _activeGameRoute = null;
  }

  /// Builds the child screen for [item] through the mix-mode registry (filled
  /// at bootstrap by `MixModeSetup.initialize`), so EVERY registered game can
  /// be hosted — a hardcoded per-game list silently missed the games added
  /// after the wheel (point and say, fill the blank, …) and opened them by
  /// route name instead, i.e. standalone: no wheel data and no onComplete, so
  /// they walked through their own questions and left to '/home'.
  ///
  /// The registry builds every game with `hideAppBar: true` (mix mode supplies
  /// the bar), so the wheel supplies it here: its close button returns to the
  /// wheel instead of leaving the lesson.
  Widget? _buildGameScreen(SpinWheelItem item) {
    final gameData = item.getRandomItem();
    if (gameData == null) return null;

    final segment = MixModeGameSegment.fromJson(
      gameData,
      fallbackOrder: item.label,
    );
    final child = MixModeGameWidgetFactory.createGameWidget(
      segment,
      _returnToWheel,
      // Games registered without a score reporter (e.g. Listen and Repeat)
      // ignore this and contribute nothing to the wheel's total.
      onScoreResult: _collectScore,
      isVisible: true,
    );
    if (child == null) return null;

    return Builder(
      builder: (BuildContext context) {
        return Scaffold(
          backgroundColor: _bgBlue,
          appBar: _buildTitleBar(
            ScreenScaler(context),
            item.name,
            _returnToWheel,
          ),
          body: child,
        );
      },
    );
  }

  /// Records one sub-game's score. Each opened game reports exactly once when
  /// it completes; the results are averaged into the wheel's single total in
  /// [_finishGame].
  void _collectScore(MixModeScoreResult result) {
    _subGameScores.add(result);
  }

  /// Pops the played game (and anything it pushed on top, e.g. the speech
  /// score screen) so the player lands back on the wheel to spin again.
  void _returnToWheel() {
    if (!mounted) return;
    final gameRoute = _activeGameRoute;
    if (gameRoute == null || !gameRoute.isActive) return;
    // The child sees game data, so it treats itself as embedded and leaves its
    // audio running on dispose; cut it before it plays over the wheel.
    unawaited(SoundService.stop());
    unawaited(SoundService.stopPrompt());
    final navigator = Navigator.of(context, rootNavigator: true);
    navigator.popUntil((route) => route == gameRoute);
    navigator.pop();
  }

  Future<void> _vibrate() async {
    try {
      if (await Vibration.hasVibrator()) {
        final hasAmplitude = await Vibration.hasAmplitudeControl();
        await Vibration.vibrate(
          duration: 500,
          amplitude: hasAmplitude ? 255 : -1,
        );
      } else {
        HapticFeedback.vibrate();
      }
    } catch (_) {
      HapticFeedback.vibrate();
    }
  }

  void _removePlayedItem(int winner) {
    _winnerController.reset();
    _badgeController.reset();
    setState(() {
      _items.removeAt(winner);
      _winnerIndex = null;
      _rotation = 0;
      _busy = false;
    });
    if (_items.isEmpty) _finishGame();
  }

  Future<void> _finishGame() async {
    setState(() => _showCongrats = true);
    unawaited(SoundService.play('assets/sounds/winner-game-sound.mp3'));
    await Future.delayed(const Duration(milliseconds: 2600));
    if (!mounted) return;

    // Report the wheel's total (average of the sub-games played) as ONE result
    // while the wheel is still the active segment, so mix mode saves it under
    // the wheel's single gameItemId before [onComplete] advances.
    if (widget.onScoreResult != null && _subGameScores.isNotEmpty) {
      widget.onScoreResult!.call(
        MixModeScoreResult.averageSpeechAttempts(_subGameScores),
      );
    }

    if (widget.onComplete != null) {
      widget.onComplete!.call();
    } else {
      Navigator.of(
        context,
        rootNavigator: true,
      ).pushNamedAndRemoveUntil('/home', (route) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ScreenScaler scaler = ScreenScaler(context);

    return Scaffold(
      backgroundColor: _bgBlue,
      appBar: widget.hideAppBar ? null : _buildAppBar(scaler),
      body: FlamingoOverlay(
        soundAssetPath: _introSoundPath,
        show: showFlamingo,
        onAnimationComplete: handleFlamingoAnimationComplete,
        child: Stack(
          children: [
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: SvgPicture.asset(
                'assets/images/speak-game-bg.svg',
                fit: BoxFit.fitWidth,
              ),
            ),
            // Decorative clouds in the sky above the wheel.
            Positioned(
              top: scaler.h(28),
              left: scaler.w(30),
              child: SvgPicture.asset(
                'assets/images/cloud3.svg',
                width: scaler.w(56),
              ),
            ),
            Positioned(
              top: scaler.h(70),
              right: scaler.w(34),
              child: SvgPicture.asset(
                'assets/images/cloud4.svg',
                width: scaler.w(44),
              ),
            ),
            Positioned(
              top: scaler.h(118),
              left: scaler.w(96),
              child: SvgPicture.asset(
                'assets/images/cloud4.svg',
                width: scaler.w(32),
              ),
            ),
            Positioned.fill(
              child: SafeArea(
                child:
                    _loading
                        ? const Center(
                          child: CircularProgressIndicator(color: _accentBlue),
                        )
                        : Center(child: _buildWheelArea(scaler)),
              ),
            ),
            if (_showCongrats) _buildCongratsOverlay(scaler),
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(ScreenScaler scaler) {
    return _buildTitleBar(
      scaler,
      widget.title ?? _dbTitle ?? 'Spin the wheel',
      _exitToGameList,
    );
  }

  /// Standalone exit, like every other game: straight back to the game list
  /// instead of whatever route opened the wheel. This bar is never shown in
  /// mix mode (which passes hideAppBar), so the lesson is never dropped here.
  void _exitToGameList() {
    unawaited(SoundService.stop());
    unawaited(SoundService.stopPrompt());
    unawaited(SoundService.stopLoop());
    Navigator.of(
      context,
      rootNavigator: true,
    ).pushNamedAndRemoveUntil('/home', (route) => false);
  }

  /// The wheel's bar, reused for the games it opens (they are built without
  /// one, see [_buildGameScreen]).
  PreferredSizeWidget _buildTitleBar(
    ScreenScaler scaler,
    String title,
    VoidCallback onClose,
  ) {
    return AppBar(
      backgroundColor: _bgBlue,
      elevation: 0,
      scrolledUnderElevation: 0,
      automaticallyImplyLeading: false,
      centerTitle: true,
      title: Text(
        title,
        style: TextStyle(
          color: _accentBlue,
          fontWeight: FontWeight.w600,
        ),
      ),
      leading: Padding(
        padding: EdgeInsets.only(left: scaler.w(16)),
        child: CustomCloseButton(onPressed: onClose),
      ),
    );
  }

  Widget _buildWheelArea(ScreenScaler scaler) {
    final wheelSize = scaler.w(340);
    final flamingoWidth = scaler.w(190);
    final flamingoHeight = flamingoWidth * 0.7;
    // The flamingo peeks from behind the wheel: only its top half shows.
    final wheelTop = flamingoHeight * 0.52;

    return SizedBox(
      width: wheelSize,
      height: wheelTop + wheelSize,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Positioned(
            top: wheelTop - flamingoHeight * 0.77,
            child: Image.asset(
              'assets/images/spin-the-wheel.png',
              width: flamingoWidth,
            ),
          ),
          Positioned(
            top: wheelTop,
            child: SizedBox(
              width: wheelSize,
              height: wheelSize,
              child: _buildWheel(scaler, wheelSize),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWheel(ScreenScaler scaler, double wheelSize) {
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        // Small pop when the wheel re-divides after a segment is removed.
        TweenAnimationBuilder<double>(
          key: ValueKey(_items.length),
          tween: Tween(begin: 0.92, end: 1.0),
          duration: const Duration(milliseconds: 450),
          curve: Curves.elasticOut,
          builder:
              (context, scale, child) =>
                  Transform.scale(scale: scale, child: child),
          child: AnimatedBuilder(
            animation: Listenable.merge([_winnerController, _badgeController]),
            builder:
                (context, child) => CustomPaint(
                  size: Size.square(wheelSize),
                  painter: SpinWheelPainter(
                    items: _items,
                    rotation: _rotation,
                    winnerIndex: _winnerIndex,
                    winnerProgress: _winnerProgress.value,
                    winnerBadgeProgress: _badgeProgress.value,
                  ),
                ),
          ),
        ),
        _buildOrbitingIcons(scaler, wheelSize),
        // The center button hides while the winning number takes its place.
        // With one game left there is nothing to spin, so the center becomes a
        // tap-to-play button showing that last game instead of SPIN.
        AnimatedScale(
          scale: _winnerIndex == null ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeIn,
          // While the flamingo intro is reading its prompt, block and dim the
          // center button so it can't be pressed until the intro finishes.
          child: IgnorePointer(
            ignoring: showFlamingo,
            child: AnimatedOpacity(
              opacity: showFlamingo ? 0.5 : 1.0,
              duration: const Duration(milliseconds: 200),
              child:
                  _items.length == 1
                      ? _buildPlayButton(scaler)
                      : _buildSpinButton(scaler),
            ),
          ),
        ),
        Positioned(
          top: scaler.h(5),
          child: Image.asset(
            'assets/images/spin-the-wheel-arrow.png',
            width: scaler.w(46),
          ),
        ),
      ],
    );
  }

  Widget _buildOrbitingIcons(ScreenScaler scaler, double wheelSize) {
    final orbitRadius = wheelSize / 2 + scaler.w(38);
    final iconSize = scaler.w(50);

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: Listenable.merge([
          _iconSpinController,
          _iconPulseController,
        ]),
        builder: (context, child) {
          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: List.generate(_orbitIconCount, (i) {
              // Offset by half a step so no icon overlaps the arrow on top.
              final angle =
                  -math.pi / 2 + (i + 0.5) * 2 * math.pi / _orbitIconCount;
              final offset =
                  Offset(math.cos(angle), math.sin(angle)) * orbitRadius;
              // Icons are always visible; they only animate while the
              // wheel is spinning.
              final spin =
                  _isSpinning
                      ? (_iconSpinController.value + i / _orbitIconCount) *
                          2 *
                          math.pi
                      : 0.0;
              final pulse =
                  _isSpinning
                      ? 0.8 +
                          0.35 *
                              math.sin(
                                2 *
                                    math.pi *
                                    (_iconPulseController.value +
                                        i / _orbitIconCount),
                              )
                      : 1.0;
              return Transform.translate(
                offset: offset,
                child: Transform.rotate(
                  angle: spin,
                  child: Transform.scale(
                    scale: pulse,
                    child: Image.asset(
                      'assets/images/spin-the-wheel-icon.png',
                      width: iconSize,
                    ),
                  ),
                ),
              );
            }),
          );
        },
      ),
    );
  }

  Widget _buildSpinButton(ScreenScaler scaler) {
    return ScaleTransition(
      scale: _buttonScale,
      child: GestureDetector(
        onTap: _onSpinPressed,
        child: Container(
          width: scaler.w(88),
          height: scaler.w(88),
          // Translucent rim: no fill here so the wheel shows through the
          // border; the white face is the inner circle below.
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.5),
              width: scaler.w(10),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: scaler.r(10),
                offset: Offset(0, scaler.h(0)),
              ),
            ],
          ),
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                'SPIN',
                style: TextStyle(
                  color: const Color(0xFFFE8C8D),
                  fontSize: scaler.f(18),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Center button shown when only one game remains: the last item itself,
  /// tapped once to open it directly (no spin). Mirrors [_buildSpinButton]'s
  /// look but shows the item's number label in place of "SPIN".
  Widget _buildPlayButton(ScreenScaler scaler) {
    final item = _items.first;
    return ScaleTransition(
      scale: _buttonScale,
      child: GestureDetector(
        onTap: _playLastItem,
        child: Container(
          width: scaler.w(88),
          height: scaler.w(88),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.5),
              width: scaler.w(10),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: scaler.r(10),
                offset: Offset(0, scaler.h(0)),
              ),
            ],
          ),
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                '${item.label}',
                style: TextStyle(
                  color: const Color(0xFFFE8C8D),
                  fontSize: scaler.f(30),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCongratsOverlay(ScreenScaler scaler) {
    return Positioned.fill(
      child: Container(
        color: Colors.white.withValues(alpha: 0.88),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Lottie.asset(
              'assets/animations/congrats.json',
              width: scaler.w(260),
              repeat: false,
            ),
            SizedBox(height: scaler.h(12)),
            Text(
              'You played them all!',
              style: TextStyle(
                color: _accentBlue,
                fontSize: scaler.f(24),
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
