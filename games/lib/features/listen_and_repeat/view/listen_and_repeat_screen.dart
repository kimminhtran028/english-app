import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:mingo_games/web/net_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:mingo_games/features/listen_and_repeat/model/listen_and_repeat_item.dart';
import 'package:mingo_games/features/listen_and_repeat/mix/listen_and_repeat_mix_adapter.dart';
import 'package:mingo_games/features/listen_and_repeat/repository/listen_and_repeat_repository.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/widgets/congrats_overlay.dart';
import 'package:mingo_games/widgets/flamingo_overlay.dart';
import 'package:mingo_games/widgets/mixins/flamingo_mix_mode_mixin.dart';
import 'package:mingo_games/widgets/custom_close_button.dart';

enum _GameStep { intro, text }

/// Listen and Repeat Game
/// Flow (2 Frames):
/// 1. Intro: Image + Play Audio 1 -> Delay 300ms -> Play Audio 2
/// 2. Step 1: Text + Play Audio 1 -> Delay 300ms -> Play Audio 2
class ListenAndRepeatScreen extends StatefulWidget {
  const ListenAndRepeatScreen({
    super.key,
    this.hideAppBar = false,
    this.gameData,
    this.onComplete,
    this.isVisible = true,
    this.title,
  });

  final bool hideAppBar;
  final Map<String, dynamic>? gameData;
  final VoidCallback? onComplete;
  final bool isVisible;
  final String? title;

  @override
  State<ListenAndRepeatScreen> createState() => _ListenAndRepeatScreenState();
}

class _ListenAndRepeatScreenState extends State<ListenAndRepeatScreen>
    with
        TickerProviderStateMixin,
        FlamingoMixModeMixin<ListenAndRepeatScreen>,
        WidgetsBindingObserver {
  final ListenAndRepeatRepository _repository = ListenAndRepeatRepository();
  final AudioPlayer _audioPlayer = AudioPlayer();
  StreamSubscription? _audioCompleteSubscription;

  List<ListenAndRepeatItem> _items = <ListenAndRepeatItem>[];
  int _currentIndex = 0;
  _GameStep _currentStep = _GameStep.intro;

  bool _isLoading = true;
  String? _errorMessage;
  Timer? _stepTimer;
  bool _isCompleted = false;
  bool _isMixMode = false;
  bool _showCongratsOverlay = false;

  @override
  bool get isVisible => widget.isVisible;

  @override
  bool get isMixMode => _isMixMode;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _isMixMode = widget.gameData != null;

    // Hide status bar
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    // Listen for audio completion to trigger the next sub-step/frame
    _resetAudioListener();

    _loadItems();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stepTimer?.cancel();
    _audioCompleteSubscription?.cancel();
    _audioPlayer.dispose();
    // Restore system UI
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  void didUpdateWidget(ListenAndRepeatScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    handleVisibilityChange(oldWidget.isVisible, widget.isVisible);

    if (widget.isVisible && !oldWidget.isVisible && !_isCompleted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _isCompleted) return;
        if (!showFlamingo) {
          _startStepSequence();
        }
      });
    } else if (!widget.isVisible && oldWidget.isVisible) {
      _pauseGame();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (!mounted || _isCompleted || !widget.isVisible) return;

    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _pauseGame();
    } else if (state == AppLifecycleState.resumed) {
      if (!showFlamingo) {
        _resetAudioListener();
        _startStepSequence();
      }
    }
  }

  void _pauseGame() {
    _stepTimer?.cancel();
    // Hủy hoàn toàn listener để sự kiện stop() không kích hoạt callbacks
    _audioCompleteSubscription?.cancel();
    _audioCompleteSubscription = null;
    _audioPlayer.stop();
  }

  @override
  void handleFlamingoAnimationComplete() {
    super.handleFlamingoAnimationComplete();
    if (!_isCompleted && widget.isVisible) {
      _startStepSequence();
    }
  }

  Future<void> _loadItems() async {
    debugPrint('[ListenAndRepeat] _loadItems called');

    if (widget.gameData != null) {
      _handleMixMode();
    } else {
      try {
        final List<ListenAndRepeatItem> items =
            await _repository.getListenAndRepeatItems();

        if (items.isEmpty) {
          setState(() {
            _errorMessage = 'No items available';
            _isLoading = false;
          });
          return;
        }

        _setupGameWithItems(items);
      } catch (e) {
        debugPrint('[ListenAndRepeat] Error loading from API: $e');
        setState(() {
          _errorMessage =
              'Failed to load game data. Please check your connection.';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _handleMixMode() async {
    try {
      final ListenAndRepeatMixAdapter adapter = ListenAndRepeatMixAdapter(
        gameData: widget.gameData,
      );
      final List<ListenAndRepeatItem> items = adapter.parseItems();

      if (items.isEmpty) {
        setState(() {
          _errorMessage = 'No valid items found';
          _isLoading = false;
        });
        return;
      }

      _setupGameWithItems(items);
    } catch (e) {
      debugPrint('[ListenAndRepeat] ERROR in mix mode: $e');
      setState(() {
        _errorMessage = 'Failed to load game data';
        _isLoading = false;
      });
    }
  }

  void _setupGameWithItems(List<ListenAndRepeatItem> items) {
    setState(() {
      _items = items;
      _currentIndex = 0;
      _currentStep = _GameStep.intro;
    });

    SchedulerBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await _preloadImages();
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      markDataLoaded();

      if (!widget.isVisible) return;

      final bool shouldShowFlamingo =
          _isMixMode
              ? !hasShownFlamingo
              : (!hasShownFlamingo && _currentIndex == 0);

      if (shouldShowFlamingo) {
        checkAndShowFlamingoOnLoad(shouldShow: true);
      } else {
        _startStepSequence();
      }
    });
  }

  /// Starts the sequence for the current index and current step
  void _startStepSequence() {
    _stepTimer?.cancel();
    if (!widget.isVisible || _isCompleted || !mounted) return;

    // Đảm bảo listener luôn được đăng ký trước khi phát audio
    _resetAudioListener();

    final ListenAndRepeatItem item = _items[_currentIndex];

    // Thêm delay ngắn để chờ animation (tuỳ chỉnh 500ms thay vì 300ms để khớp với duration 400ms)
    _stepTimer = Timer(const Duration(milliseconds: 500), () {
      if (!mounted || !widget.isVisible) return;

      switch (_currentStep) {
        case _GameStep.intro:
          // FRAME 1: Hình ảnh + Audio 1 -> Audio 2
          _playAudioInFrame(item.audio1);
          break;
        case _GameStep.text:
          // FRAME 2: Text + Play Audio 1 -> Audio 2
          _playAudioInFrame(item.audio1);
          break;
      }
    });
  }

  /// Logic to handle what happens after an audio finishes playing
  void _handleAudioComplete() {
    // Guard: nếu game đã bị ẩn, không làm gì cả
    if (!mounted || _isCompleted || !widget.isVisible) return;

    switch (_currentStep) {
      case _GameStep.intro:
        // Audio 1 just finished in Intro phase - wait 300ms then play Audio 2
        _stepTimer = Timer(const Duration(milliseconds: 300), () {
          if (!mounted || !widget.isVisible) return;
          final ListenAndRepeatItem item = _items[_currentIndex];
          _playAudioInFrame(item.audio2, isSecondPart: true);
        });
        break;

      case _GameStep.text:
        // Audio 1 finished - wait 300ms then play Audio 2
        _stepTimer = Timer(const Duration(milliseconds: 300), () {
          if (!mounted || !widget.isVisible) return;
          final ListenAndRepeatItem item = _items[_currentIndex];
          _playAudioInFrame(item.audio2, isSecondPart: true);
        });
        break;
    }
  }

  void _playAudioInFrame(String? url, {bool isSecondPart = false}) {
    // Guard: không phát tiếng nếu game đã bị ẩn hoặc hoàn thành
    if (!mounted || !widget.isVisible || _isCompleted) return;

    if (url == null || url.isEmpty) {
      if (isSecondPart) {
        if (_currentStep == _GameStep.intro) {
          setState(() => _currentStep = _GameStep.text);
          _startStepSequence();
        } else {
          _advanceToNextItem();
        }
      } else {
        _handleAudioComplete();
      }
      return;
    }

    _audioPlayer.stop();
    _audioPlayer.play(UrlSource(url));

    // Override listener để phân biệt Audio 2 kết thúc
    if (isSecondPart) {
      _audioCompleteSubscription?.cancel();
      _audioCompleteSubscription = _audioPlayer.onPlayerComplete.listen((_) {
        if (!mounted || !widget.isVisible) return;
        
        if (_currentStep == _GameStep.intro) {
          setState(() => _currentStep = _GameStep.text);
          _resetAudioListener();
          _startStepSequence();
        } else {
          _stepTimer = Timer(const Duration(milliseconds: 800), () {
            if (!mounted || !widget.isVisible) return;
            _advanceToNextItem();
          });
        }
      });
    }
  }

  void _resetAudioListener() {
    _audioCompleteSubscription?.cancel();
    _audioCompleteSubscription = _audioPlayer.onPlayerComplete.listen((_) {
      _handleAudioComplete();
    });
  }

  void _advanceToNextItem() {
    if (!mounted || _isCompleted || !widget.isVisible) return;

    if (_currentIndex < _items.length - 1) {
      setState(() {
        _currentIndex++;
        _currentStep = _GameStep.intro;
      });
      _startStepSequence();
    } else {
      _onGameComplete();
    }
  }

  Future<void> _preloadImages() async {
    if (_items.isEmpty || !mounted) return;
    final List<Future<void>> preloadFutures = <Future<void>>[];
    for (final ListenAndRepeatItem item in _items) {
      if (item.image.isNotEmpty) {
        preloadFutures.add(
          precacheImage(
            CachedNetworkImageProvider(item.image),
            context,
          ).catchError((dynamic error) => null),
        );
      }
    }
    await Future.wait(preloadFutures);
  }

  Future<void> _onGameComplete() async {
    if (_isCompleted) return;
    _pauseGame();

    if (!mounted) return;
    setState(() {
      _showCongratsOverlay = true;
    });
  }

  void _finishAndComplete() {
    if (!mounted || _isCompleted) return;
    setState(() {
      _isCompleted = true;
      _showCongratsOverlay = false;
    });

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

  void _onBackPressed() {
    _pauseGame();
    Navigator.of(
      context,
      rootNavigator: true,
    ).pushNamedAndRemoveUntil('/home', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final ScreenScaler scaler = ScreenScaler(context);

    Widget content;

    if (_isLoading) {
      content = _buildLoadingState(scaler);
    } else if (_errorMessage != null) {
      content = _buildErrorState(scaler);
    } else if (_items.isEmpty) {
      content = _buildErrorState(scaler);
    } else {
      content = Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Column(
            children: <Widget>[
              if (!widget.hideAppBar) _buildAppBar(scaler),
              Expanded(child: _buildGameContent(scaler)),
            ],
          ),
        ),
      );
    }

    return CongratsOverlay(
      show: _showCongratsOverlay,
      playWinnerSound: false,
      onAnimationComplete: _finishAndComplete,
      child: FlamingoOverlay(
        soundAssetPath: 'assets/sounds/listen-and-repeat.mp3',
        show: showFlamingo,
        onAnimationComplete: handleFlamingoAnimationComplete,
        child: content,
      ),
    );
  }

  Widget _buildAppBar(ScreenScaler scaler) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: scaler.w(16),
        vertical: scaler.h(12),
      ),
      child: Row(
        children: <Widget>[
          CustomCloseButton(onPressed: _onBackPressed),
          Expanded(
            child: Text(
              widget.title ?? 'Listen and Repeat',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: scaler.f(20),
                fontWeight: FontWeight.w600,
                color: const Color(0xFF2EABFB),
              ),
            ),
          ),
          SizedBox(width: scaler.w(40)),
        ],
      ),
    );
  }

  Widget _buildGameContent(ScreenScaler scaler) {
    if (_items.isEmpty || _currentIndex >= _items.length) {
      return const SizedBox.shrink();
    }

    final ListenAndRepeatItem item = _items[_currentIndex];

    Widget centralWidget;

    switch (_currentStep) {
      case _GameStep.intro:
        // Frame 1: Chỉ hiện Hình ảnh
        centralWidget = Center(
          key: const ValueKey('frame_image'),
          child: Padding(
            padding: EdgeInsets.all(scaler.w(30)),
            child: CachedNetworkImage(
              imageUrl: item.image,
              fit: BoxFit.contain,
              placeholder:
                  (context, url) => Center(
                    child: CircularProgressIndicator(strokeWidth: scaler.w(2)),
                  ),
              errorWidget:
                  (context, url, error) => Icon(
                    Icons.image_not_supported,
                    size: scaler.w(48),
                    color: Colors.grey.shade400,
                  ),
            ),
          ),
        );
        break;

      case _GameStep.text:
        // Frame 2: Chỉ hiện Text 1
        centralWidget = Center(
          key: const ValueKey('frame_text'),
          child: _buildTextDisplay(
            scaler,
            item.text1.isNotEmpty ? item.text1 : item.text,
            90,
          ),
        );
        break;
    }

    return Container(
      width: double.infinity,
      color: Colors.white,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 400),
        transitionBuilder: (Widget child, Animation<double> animation) {
          return FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.9, end: 1.0).animate(
                CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
              ),
              child: child,
            ),
          );
        },
        child: centralWidget,
      ),
    );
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
            fontWeight: FontWeight.bold,
            color: const Color(0xFF0D47A1),
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  Widget _buildLoadingState(ScreenScaler scaler) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CircularProgressIndicator(strokeWidth: scaler.w(3)),
            SizedBox(height: scaler.h(16)),
            Text(
              'Loading...',
              style: TextStyle(
                fontSize: scaler.f(16),
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(ScreenScaler scaler) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: scaler.w(32)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.error_outline,
                size: scaler.w(64),
                color: Colors.red.shade300,
              ),
              SizedBox(height: scaler.h(16)),
              Text(
                _errorMessage ?? 'An error occurred',
                style: TextStyle(
                  fontSize: scaler.f(16),
                  color: Colors.grey.shade700,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
