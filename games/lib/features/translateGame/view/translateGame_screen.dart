import 'package:mingo_games/widgets/congrats_overlay.dart';
import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:lottie/lottie.dart';
import 'package:mingo_games/l10n/l10n_extension.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/core/services/streak_service.dart';
import 'package:mingo_games/widgets/streak_celebration_overlay.dart';
import 'package:mingo_games/widgets/flamingo_overlay.dart';
import 'package:mingo_games/utils/sound_service.dart';
import 'package:mingo_games/widgets/mixins/flamingo_mix_mode_mixin.dart';
import 'package:mingo_games/widgets/custom_close_button.dart';
import '../model/translateGame_model.dart';
import '../repository/translateGame_repository.dart';
import '../utils/translateGame_helper.dart';
import '../services/translate_game_data_service.dart';
import '../services/audio_service.dart';
import '../mix/translate_game_mix_adapter.dart';

final List<Map<String, dynamic>> translationList = [
  {
    'english': 'They work here',
    'vietnamese': ['Họ', 'làm việc', 'ở đây'],
    'correctOrder': ['Họ', 'làm việc', 'ở đây'],
  },
  {
    'english': 'I love you',
    'vietnamese': ['Tôi', 'yêu', 'bạn'],
    'correctOrder': ['Tôi', 'yêu', 'bạn'],
  },
  {
    'english': 'Good morning',
    'vietnamese': ['Chào', 'buổi sáng'],
    'correctOrder': ['Chào', 'buổi sáng'],
  },
  {
    'english': 'How are you?',
    'vietnamese': ['Bạn', 'có', 'khỏe', 'không?'],
    'correctOrder': ['Bạn', 'có', 'khỏe', 'không?'],
  },
  {
    'english': 'See you later',
    'vietnamese': ['Hẹn', 'gặp lại', 'sau'],
    'correctOrder': ['Hẹn', 'gặp lại', 'sau'],
  },
];

class _WidgetMetrics {
  const _WidgetMetrics({required this.offset, required this.size});

  final Offset offset;
  final Size size;
}

class _ActiveTileFlight {
  const _ActiveTileFlight({
    required this.slotIndex,
    required this.controller,
    required this.overlayEntry,
    required this.isReturn,
    this.wordData,
  });

  final int slotIndex;
  final AnimationController controller;
  final OverlayEntry overlayEntry;
  final bool isReturn;
  final Map<String, dynamic>? wordData;
}

class TranslateGameScreen extends StatefulWidget {
  const TranslateGameScreen({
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
  State<TranslateGameScreen> createState() => _TranslateGameScreenState();
}

class _TranslateGameScreenState extends State<TranslateGameScreen>
    with TickerProviderStateMixin, FlamingoMixModeMixin<TranslateGameScreen> {
  final TranslateGameAudioService _audio = TranslateGameAudioService();
  final StreakService _streakService = StreakService();
  late final FlutterTts _flutterTts;
  late ScreenScaler scaler;
  final TranslateGameRepository _repository = TranslateGameRepository();

  @override
  bool get isVisible => widget.isVisible;

  @override
  bool get isMixMode => widget.gameData != null;

  List<TranslateGameItem> _gameItems = [];
  bool _isLoadingGames = true;
  String? _errorMessage;
  int _currentGameIndex = 0;
  bool _isLoadingMore = false;

  final TranslateGameDataService _dataService = TranslateGameDataService();

  String englishSentence = '';
  late List<Map<String, dynamic>> draggableWords;
  late List<String> placedWords;
  late List<int?> placedWordIds;
  late List<String> correctOrder;
  bool _answerCorrect = false;
  bool _showResult = false;
  bool _showCongratsOverlay = false;
  String _animationKey = '';
  final Map<int, GlobalKey> _wordKeys = <int, GlobalKey>{};
  final Map<int, GlobalKey> _slotKeys = <int, GlobalKey>{};
  final Set<int> _animatingSlots = <int>{};
  final Map<int, _ActiveTileFlight> _activeFlights = <int, _ActiveTileFlight>{};

  @override
  void initState() {
    super.initState();
    _audio.initialize();
    _flutterTts = FlutterTts();
    _initTts();
    draggableWords = <Map<String, dynamic>>[];
    placedWords = <String>[];
    placedWordIds = <int?>[];
    correctOrder = <String>[];
    _animationKey = DateTime.now().millisecondsSinceEpoch.toString();
    if (widget.gameData != null) {
      try {
        final adapter = TranslateGameMixAdapter(gameData: widget.gameData);
        final items = adapter.parseQuestions();

        if (items.isEmpty) {
          _errorMessage = 'Invalid game data format';
          _isLoadingGames = false;
        } else {
          _gameItems = items;
          _isLoadingGames = false;
          _currentGameIndex = 0;
          if (!isMixMode) {
            _streakService.startSession(totalTargets: items.length);
          }
          _startNewGame();
        }
      } catch (e) {
        _errorMessage = 'Invalid game data format';
        _isLoadingGames = false;
      }
    } else {
      _loadGameItems();
    }
  }

  Future<void> _loadGameItems() async {
    setState(() {
      _isLoadingGames = true;
      _errorMessage = null;
    });

    try {
      if (_dataService.cachedItems.isNotEmpty) {
        _gameItems = _dataService.cachedItems;
        setState(() {
          _isLoadingGames = false;
        });
        if (_gameItems.isNotEmpty && !isMixMode) {
          _streakService.startSession(totalTargets: _gameItems.length);
        }
        _startNewGame();
        return;
      }

      final items = await _repository.getTranslateGameItems();
      final validItems = TranslateGameHelper.filterValidItems(items);

      if (mounted) {
        setState(() {
          _gameItems = validItems;
          _isLoadingGames = false;
        });
        if (_gameItems.isNotEmpty && !isMixMode) {
          _streakService.startSession(totalTargets: _gameItems.length);
          _startNewGame();
        } else {
          setState(() {
            _errorMessage = 'No valid game items found';
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to load games. Please check your connection.';
          _isLoadingGames = false;
        });
      }
    }
  }

  @override
  void dispose() {
    SoundService.stop();
    _audio.dispose();
    _flutterTts.stop();
    if (!isMixMode) {
      _streakService.resetSession();
    }
    _cancelAllFlights();
    super.dispose();
  }

  void _initTts() async {
    await _flutterTts.setLanguage('en-US');
    await _flutterTts.setSpeechRate(0.8);
    await _flutterTts.setVolume(1.0);
    await _flutterTts.setPitch(1.0);
  }

  Future<void> _speakSentence() async {
    if (englishSentence.isEmpty) {
      return;
    }

    if (_gameItems.isNotEmpty &&
        _currentGameIndex < _gameItems.length &&
        _gameItems[_currentGameIndex].audio != null &&
        _gameItems[_currentGameIndex].audio!.isNotEmpty) {
      final audioUrl = _gameItems[_currentGameIndex].audio!;

      try {
        await _audio.playAudioAndWait(audioUrl);
        return;
      } catch (e) {}
    }

    try {
      final completer = Completer<void>();
      _flutterTts.setCompletionHandler(() {
        if (!completer.isCompleted) {
          completer.complete();
        }
      });
      await _flutterTts.speak(englishSentence);
      await completer.future;
    } catch (e) {}
  }

  void _playDropSound() {
    _audio.playDropSound();
  }

  void _startNewGame() {
    _createNewSentence();
  }

  void _createNewSentence() {
    _resetAnimationCaches();
    setState(() {
      if (_gameItems.isNotEmpty && _currentGameIndex < _gameItems.length) {
        final currentItem = _gameItems[_currentGameIndex];
        englishSentence = currentItem.sample.trim();

        final vietnameseWords = List<String>.from(currentItem.separate);
        correctOrder = List<String>.from(currentItem.separate);

        final shuffledWords = TranslateGameHelper.shuffleWords(vietnameseWords);

        draggableWords = <Map<String, dynamic>>[];
        for (int i = 0; i < shuffledWords.length; i++) {
          draggableWords.add({
            'word': shuffledWords[i],
            'id': i,
            'isPlaced': false,
            'isReturning': false,
            'placedSlot': null,
          });
        }
      } else {
        final Random random = Random();
        final oldSentence = englishSentence;

        Map<String, dynamic> sentenceData;
        if (oldSentence.isEmpty) {
          sentenceData =
              translationList[random.nextInt(translationList.length)];
        } else {
          do {
            sentenceData =
                translationList[random.nextInt(translationList.length)];
          } while (sentenceData['english'] == oldSentence &&
              translationList.length > 1);
        }

        englishSentence = sentenceData['english']!;
        correctOrder = List<String>.from(sentenceData['correctOrder']);

        draggableWords = <Map<String, dynamic>>[];
        final List<String> vietnameseWords = List<String>.from(
          sentenceData['vietnamese'],
        );
        final shuffledWords = TranslateGameHelper.shuffleWords(vietnameseWords);

        for (int i = 0; i < shuffledWords.length; i++) {
          draggableWords.add({
            'word': shuffledWords[i],
            'id': i,
            'isPlaced': false,
            'isReturning': false,
            'placedSlot': null,
          });
        }
      }

      placedWords = List<String>.filled(correctOrder.length, '');
      placedWordIds = List<int?>.filled(correctOrder.length, null);

      _answerCorrect = false;
      _showResult = false;
      _animationKey = DateTime.now().millisecondsSinceEpoch.toString();
    });

    // Trigger flamingo check after widget rebuild to ensure state is stable
    final shouldShowFlamingo =
        isMixMode
            ? !hasShownFlamingo
            : (!hasShownFlamingo &&
                !_isLoadingGames &&
                _gameItems.isNotEmpty &&
                _currentGameIndex == 0);

    if (shouldShowFlamingo) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !hasShownFlamingo) {
          checkAndShowFlamingoOnLoad(shouldShow: true);
        }
      });
    }
  }

  void _resetAnimationCaches() {
    _wordKeys.clear();
    _slotKeys.clear();
    _animatingSlots.clear();
    _cancelAllFlights();
  }

  void _cancelAllFlights() {
    if (_activeFlights.isEmpty) {
      return;
    }
    final flights = _activeFlights.values.toList();
    _activeFlights.clear();
    for (final flight in flights) {
      flight.overlayEntry.remove();
      flight.controller.stop();
      flight.controller.dispose();
      _finishSlotAnimation(
        flight.slotIndex,
        isReturn: flight.isReturn,
        wordData: flight.wordData,
        shouldSetState: false,
      );
    }
  }

  void _finishSlotAnimation(
    int slotIndex, {
    required bool isReturn,
    Map<String, dynamic>? wordData,
    bool shouldSetState = true,
  }) {
    void update() {
      _animatingSlots.remove(slotIndex);
      if (isReturn && wordData != null) {
        wordData['isReturning'] = false;
      }
    }

    if (!shouldSetState || !mounted) {
      update();
      return;
    }

    setState(update);
  }

  void _handleNextQuestion() {
    if (_answerCorrect) {
      // Nếu ở chế độ Mix Mode (có gameData và onComplete), gọi callback chuyển màn
      if (widget.gameData != null && widget.onComplete != null) {
        widget.onComplete!();
        return;
      }
      final nextIndex = _currentGameIndex + 1;
      if (nextIndex >= _gameItems.length) {
        SoundService.stop();
        Navigator.of(
          context,
          rootNavigator: true,
        ).pushNamedAndRemoveUntil('/home', (route) => false);
        return;
      }
      setState(() {
        _currentGameIndex = nextIndex;
      });
      _createNewSentence();
      _loadMoreItemsIfNeeded();
    } else {
      setState(() {
        for (var wordData in draggableWords) {
          wordData['isPlaced'] = false;
          wordData['isReturning'] = false;
          wordData['placedSlot'] = null;
        }
        placedWords = List<String>.filled(correctOrder.length, '');
        placedWordIds = List<int?>.filled(correctOrder.length, null);
        _showResult = false;
        _answerCorrect = false;
        _animationKey = DateTime.now().millisecondsSinceEpoch.toString();
        _animatingSlots.clear();
      });
      _cancelAllFlights();
    }
  }

  void _loadMoreItemsIfNeeded() {
    final threshold = (_gameItems.length * 0.75).floor();
    if (_currentGameIndex >= threshold &&
        !_isLoadingMore &&
        _gameItems.isNotEmpty) {
      _loadMoreItems();
    }
  }

  Future<void> _loadMoreItems() async {
    if (_isLoadingMore) return;

    setState(() {
      _isLoadingMore = true;
    });

    try {
      await _dataService.loadMoreItems();

      if (mounted) {
        setState(() {
          _gameItems = _dataService.cachedItems;
          _isLoadingMore = false;
        });
        if (_gameItems.isNotEmpty) {
          _streakService.updateTotalTargets(_gameItems.length);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingMore = false;
        });
      }
    }
  }

  _WidgetMetrics? _measureWidget(GlobalKey? key) {
    if (key == null) return null;
    final BuildContext? ctx = key.currentContext;
    if (ctx == null) return null;
    final RenderObject? renderObject = ctx.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) {
      return null;
    }
    final Offset offset = renderObject.localToGlobal(Offset.zero);
    return _WidgetMetrics(offset: offset, size: renderObject.size);
  }

  Map<String, dynamic>? _getWordDataById(int? wordId) {
    if (wordId == null) return null;
    for (final wordData in draggableWords) {
      if (wordData['id'] == wordId) {
        return wordData;
      }
    }
    return null;
  }

  void _handleWordTap(Map<String, dynamic> wordData) {
    if (_showResult || (wordData['isPlaced'] as bool? ?? false)) {
      return;
    }

    final int slotIndex = placedWords.indexWhere((word) => word.isEmpty);
    if (slotIndex == -1) {
      return;
    }

    final int wordId = wordData['id'] as int;
    final GlobalKey? wordKey = _wordKeys[wordId];
    final _WidgetMetrics? startMetrics = _measureWidget(wordKey);

    _playDropSound();

    setState(() {
      placedWords[slotIndex] = wordData['word'] as String;
      placedWordIds[slotIndex] = wordId;
      wordData['isPlaced'] = true;
      wordData['isReturning'] = false;
      wordData['placedSlot'] = slotIndex;
      _animatingSlots.add(slotIndex);
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        _finishSlotAnimation(slotIndex, isReturn: false, shouldSetState: false);
        return;
      }
      final GlobalKey slotKey = _slotKeys.putIfAbsent(
        slotIndex,
        () => GlobalKey(),
      );
      final _WidgetMetrics? endMetrics = _measureWidget(slotKey);
      if (startMetrics != null && endMetrics != null) {
        _startTileFlight(
          word: wordData['word'] as String,
          slotIndex: slotIndex,
          startMetrics: startMetrics,
          endMetrics: endMetrics,
          isReturn: false,
          wordData: wordData,
        );
      } else {
        _finishSlotAnimation(
          slotIndex,
          isReturn: false,
          shouldSetState: mounted,
        );
      }

      if (placedWords.every((word) => word.isNotEmpty)) {
        Future.delayed(const Duration(milliseconds: 200), () {
          if (mounted && !_showResult) {
            _checkAnswer();
          }
        });
      }
    });
  }

  void _handlePlacedWordTap(int index) {
    if (_showResult) {
      return;
    }
    if (index < 0 || index >= placedWords.length) {
      return;
    }

    final String currentWord = placedWords[index];
    if (currentWord.isEmpty) {
      return;
    }

    final int? wordId = placedWordIds[index];
    final Map<String, dynamic>? wordData = _getWordDataById(wordId);
    final GlobalKey? slotKey = _slotKeys[index];
    final _WidgetMetrics? startMetrics = _measureWidget(slotKey);

    _audio.playDropSound();

    setState(() {
      placedWords[index] = '';
      placedWordIds[index] = null;
      if (wordData != null) {
        wordData['isPlaced'] = false;
        wordData['isReturning'] = true;
        wordData['placedSlot'] = null;
      }
      _animatingSlots.add(index);
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        _finishSlotAnimation(
          index,
          isReturn: true,
          wordData: wordData,
          shouldSetState: false,
        );
        return;
      }
      final GlobalKey? wordKey = wordId != null ? _wordKeys[wordId] : null;
      final _WidgetMetrics? endMetrics = _measureWidget(wordKey);
      if (startMetrics != null && endMetrics != null) {
        _startTileFlight(
          word: currentWord,
          slotIndex: index,
          startMetrics: startMetrics,
          endMetrics: endMetrics,
          isReturn: true,
          wordData: wordData,
        );
      } else {
        _finishSlotAnimation(
          index,
          isReturn: true,
          wordData: wordData,
          shouldSetState: mounted,
        );
      }
    });
  }

  void _startTileFlight({
    required String word,
    required int slotIndex,
    required _WidgetMetrics startMetrics,
    required _WidgetMetrics endMetrics,
    required bool isReturn,
    Map<String, dynamic>? wordData,
  }) {
    final OverlayState? overlayState = Overlay.of(context);
    if (overlayState == null) {
      _finishSlotAnimation(slotIndex, isReturn: isReturn, wordData: wordData);
      return;
    }

    final Offset adjustedEnd = Offset(
      endMetrics.offset.dx +
          (endMetrics.size.width - startMetrics.size.width) / 2,
      endMetrics.offset.dy +
          (endMetrics.size.height - startMetrics.size.height) / 2,
    );

    final AnimationController controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );

    final Animation<Offset> positionAnimation = Tween<Offset>(
      begin: startMetrics.offset,
      end: adjustedEnd,
    ).animate(
      CurvedAnimation(parent: controller, curve: Curves.easeInOutCubic),
    );

    final Animation<double> scaleAnimation = Tween<double>(
      begin: 0.9,
      end: 1.0,
    ).animate(CurvedAnimation(parent: controller, curve: Curves.easeOutBack));

    final Animation<double> opacityAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: controller, curve: Curves.easeInOut));

    final OverlayEntry entry = OverlayEntry(
      builder: (context) {
        final Offset currentOffset = positionAnimation.value;
        return Positioned(
          left: currentOffset.dx,
          top: currentOffset.dy,
          child: Opacity(
            opacity: opacityAnimation.value,
            child: Transform.scale(
              scale: scaleAnimation.value,
              child: SizedBox(
                width: startMetrics.size.width,
                height: startMetrics.size.height,
                child: _buildWordChipContent(word),
              ),
            ),
          ),
        );
      },
    );

    controller.addListener(() {
      entry.markNeedsBuild();
    });

    controller.addStatusListener((status) {
      if (status == AnimationStatus.completed ||
          status == AnimationStatus.dismissed) {
        _completeTileAnimation(slotIndex);
      }
    });

    overlayState.insert(entry);

    _activeFlights[slotIndex] = _ActiveTileFlight(
      slotIndex: slotIndex,
      controller: controller,
      overlayEntry: entry,
      isReturn: isReturn,
      wordData: wordData,
    );

    controller.forward(from: 0);
  }

  void _completeTileAnimation(int slotIndex) {
    final _ActiveTileFlight? flight = _activeFlights.remove(slotIndex);
    if (flight == null) {
      return;
    }

    flight.overlayEntry.remove();
    flight.controller.dispose();

    _finishSlotAnimation(
      slotIndex,
      isReturn: flight.isReturn,
      wordData: flight.wordData,
    );
  }

  Widget _buildWordChipContent(String word) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: scaler.s(17),
        vertical: scaler.s(8.5),
      ),
      margin: EdgeInsets.all(scaler.s(4)),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(scaler.r(21)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            offset: const Offset(0, 2),
            blurRadius: 4,
          ),
        ],
      ),
      child: Text(
        word,
        style: TextStyle(
          fontSize: scaler.f(17),
          color: Colors.black,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Colors.blue),
          ),
          SizedBox(height: scaler.h(20)),
          Text(
            'Loading games...',
            style: TextStyle(
              color: Colors.black87,
              fontSize: scaler.f(16),
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: scaler.pa(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: scaler.s(64), color: Colors.red),
            SizedBox(height: scaler.h(20)),
            Text(
              _errorMessage ?? 'Failed to load games',
              style: TextStyle(
                color: Colors.black87,
                fontSize: scaler.f(18),
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: scaler.h(20)),
            ElevatedButton(
              onPressed: () {
                _loadGameItems();
              },
              child: Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }

  Color _getWordColor(String word, int index) {
    if (!_showResult) {
      return Colors.black87;
    }

    if (_answerCorrect) {
      return const Color(0xFF199219);
    } else {
      if (index < correctOrder.length && word == correctOrder[index]) {
        return const Color(0xFF199219);
      } else {
        return const Color(0xFFE05348);
      }
    }
  }

  Color _getContainerColor(String word, int index) {
    return Colors.white;
  }

  Widget _buildClickableWord(Map<String, dynamic> wordData) {
    final String word = wordData['word'];
    final int wordId = wordData['id'] as int;
    final GlobalKey wordKey = _wordKeys.putIfAbsent(wordId, () => GlobalKey());
    final bool isReturning = wordData['isReturning'] == true;

    return SizedBox(
      key: wordKey,
      child: IgnorePointer(
        ignoring: isReturning,
        child: Opacity(
          opacity: isReturning ? 0.0 : 1.0,
          child: GestureDetector(
            onTap: () {
              _handleWordTap(wordData);
            },
            child: _buildWordChipContent(word),
          ),
        ),
      ),
    );
  }

  Future<void> _checkAnswer() async {
    if (placedWords.every((word) => word.isNotEmpty)) {
      final isCorrect = placedWords.join(' ') == correctOrder.join(' ');
      setState(() {
        _answerCorrect = isCorrect;
        _showResult = true;
        _animationKey = DateTime.now().millisecondsSinceEpoch.toString();
      });

      if (!isMixMode) {
        _streakService.recordAnswer(isCorrect: isCorrect);
      }

      if (isCorrect) {
        final hasAudio =
            _gameItems.isNotEmpty &&
            _currentGameIndex < _gameItems.length &&
            _gameItems[_currentGameIndex].audio != null &&
            _gameItems[_currentGameIndex].audio!.isNotEmpty;

        if (!hasAudio) {
          await _speakSentence();
        }

        if (mounted) {
          setState(() {
            _showCongratsOverlay = true;
          });
        }
      } else {
        await _audio.playWrongSound();
        await Future.delayed(const Duration(milliseconds: 2000));

        if (mounted && !_answerCorrect) {
          setState(() {
            for (var wordData in draggableWords) {
              wordData['isPlaced'] = false;
              wordData['isReturning'] = false;
              wordData['placedSlot'] = null;
            }
            placedWords = List<String>.filled(correctOrder.length, '');
            placedWordIds = List<int?>.filled(correctOrder.length, null);
            _showResult = false;
            _answerCorrect = false;
            _animationKey = DateTime.now().millisecondsSinceEpoch.toString();
            _animatingSlots.clear();
          });
          _cancelAllFlights();
        }
      }
    }
  }

  @override
  void didUpdateWidget(TranslateGameScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    handleVisibilityChange(oldWidget.isVisible, widget.isVisible);
  }

  @override
  Widget build(BuildContext context) {
    scaler = ScreenScaler(context);
    final child = CongratsOverlay(
      show: _showCongratsOverlay,
      pronunciationAudioUrl: (_gameItems.isNotEmpty && _currentGameIndex < _gameItems.length)
          ? _gameItems[_currentGameIndex].audio
          : null,
      onAnimationComplete: () {
        setState(() {
          _showCongratsOverlay = false;
        });
        if (mounted) {
          _handleNextQuestion();
        }
      },
      child: FlamingoOverlay(
        soundAssetPath: 'assets/sounds/arrange-the-words.mp3',
        show: showFlamingo,
        onAnimationComplete: handleFlamingoAnimationComplete,
        child: Scaffold(
          backgroundColor: Colors.white,
          appBar:
              widget.hideAppBar || isMixMode
                  ? null
                  : AppBar(
                    automaticallyImplyLeading: false,
                    centerTitle: true,
                    title: Text(
                      widget.title ?? 'Translate Game',
                      style: TextStyle(
                        color: const Color(0xFF2EABFB),
                        fontSize: scaler.f(20),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    backgroundColor: Colors.white,
                    elevation: 0,
                    shadowColor: Colors.transparent,
                    surfaceTintColor: Colors.transparent,
                    scrolledUnderElevation: 0,
                    leading: Padding(
                      padding: EdgeInsets.only(left: scaler.w(16)),
                      child: CustomCloseButton(
                        onPressed: () {
                          SoundService.stop();
                          Navigator.of(
                            context,
                            rootNavigator: true,
                          ).pushNamedAndRemoveUntil('/home', (route) => false);
                        },
                      ),
                    ),
                  ),
          body: SafeArea(
            child:
                _isLoadingGames
                    ? _buildLoadingState()
                    : (_errorMessage != null && _gameItems.isEmpty)
                    ? _buildErrorState()
                    : Padding(
                      padding: scaler.pa(20.0),
                      child: Column(
                        children: [
                          SizedBox(height: scaler.h(10)),

                          // Padding(
                          //   padding: scaler.p(20, 0),
                          //   child: Align(
                          //     alignment: Alignment.centerLeft,
                          //     child: Text(
                          //       context.l10n.translate_into_vietnamese,
                          //       style: TextStyle(
                          //         fontSize: scaler.f(16),
                          //         color: Colors.grey,
                          //         fontWeight: FontWeight.w500,
                          //       ),
                          //     ),
                          //   ),
                          // ),
                          // SizedBox(height: scaler.h(10)),
                          Container(
                            width: double.infinity,
                            padding: EdgeInsets.only(
                              left: scaler.s(20),
                              right: scaler.s(20),
                              bottom: scaler.s(20),
                              top: scaler.s(1),
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              border: Border(
                                bottom: BorderSide(
                                  color: Colors.black.withOpacity(0.2),
                                  width: 0.5,
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    englishSentence,
                                    style: TextStyle(
                                      fontSize: scaler.f(18),
                                      fontWeight: FontWeight.w500,
                                      color: Colors.black87,
                                    ),
                                  ),
                                ),
                                IgnorePointer(
                                  ignoring:
                                      showFlamingo &&
                                      !flamingoAnimationComplete,
                                  child: Opacity(
                                    opacity:
                                        (showFlamingo &&
                                                !flamingoAnimationComplete)
                                            ? 0.5
                                            : 1.0,
                                    child: GestureDetector(
                                      onTap: () {
                                        if (!(showFlamingo &&
                                            !flamingoAnimationComplete)) {
                                          _speakSentence(); // Only speak, no drop sound
                                        }
                                      },
                                      child: Container(
                                        padding: scaler.pa(8),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            scaler.r(20),
                                          ),
                                          border: Border.all(
                                            color:
                                                (showFlamingo &&
                                                        !flamingoAnimationComplete)
                                                    ? Colors.grey[400]!
                                                    : Colors.grey[300]!,
                                            width: 0,
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.volume_up_sharp,
                                          color:
                                              (showFlamingo &&
                                                      !flamingoAnimationComplete)
                                                  ? const Color(0xFF9CA3AF)
                                                  : Colors.black,
                                          size: scaler.s(20),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          SizedBox(height: scaler.h(10)),

                          // Hide answer section when flamingo animation is playing
                          if (!(showFlamingo && !flamingoAnimationComplete))
                            Container(
                              width: double.infinity,
                              height: scaler.h(200), // Fixed height
                              padding: EdgeInsets.only(
                                left: scaler.s(20),
                                right: scaler.s(20),
                                bottom: scaler.s(20),
                              ),
                              margin: EdgeInsets.symmetric(
                                vertical: scaler.s(20),
                              ),
                              decoration: BoxDecoration(color: Colors.white),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  if (placedWords.any(
                                    (word) => word.isNotEmpty,
                                  ))
                                    Wrap(
                                      alignment: WrapAlignment.center,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.start,
                                      children:
                                          placedWords
                                              .asMap()
                                              .entries
                                              .where(
                                                (entry) =>
                                                    entry.value.isNotEmpty,
                                              )
                                              .map((entry) {
                                                final int index = entry.key;
                                                final String word = entry.value;
                                                final GlobalKey slotKey =
                                                    _slotKeys.putIfAbsent(
                                                      index,
                                                      () => GlobalKey(),
                                                    );
                                                final bool isAnimating =
                                                    _animatingSlots.contains(
                                                      index,
                                                    );
                                                return SizedBox(
                                                  key: slotKey,
                                                  child: GestureDetector(
                                                    onTap:
                                                        (_showResult ||
                                                                isAnimating)
                                                            ? null
                                                            : () {
                                                              _handlePlacedWordTap(
                                                                index,
                                                              );
                                                            },
                                                    child: Opacity(
                                                      opacity:
                                                          isAnimating
                                                              ? 0.0
                                                              : 1.0,
                                                      child: Container(
                                                        padding:
                                                            EdgeInsets.symmetric(
                                                              horizontal: scaler
                                                                  .s(17),
                                                              vertical: scaler
                                                                  .s(10.5),
                                                            ),
                                                        margin: EdgeInsets.all(
                                                          scaler.s(5.25),
                                                        ),
                                                        decoration: BoxDecoration(
                                                          color:
                                                              _getContainerColor(
                                                                word,
                                                                index,
                                                              ),
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                scaler.r(21),
                                                              ),
                                                          border: Border(
                                                            bottom: BorderSide(
                                                              color:
                                                                  Colors
                                                                      .grey[400]!,
                                                              width: 2,
                                                            ),
                                                          ),
                                                          boxShadow: [
                                                            BoxShadow(
                                                              color: Colors
                                                                  .black
                                                                  .withOpacity(
                                                                    0.16,
                                                                  ),
                                                              offset:
                                                                  const Offset(
                                                                    0,
                                                                    4,
                                                                  ),
                                                              blurRadius: 8,
                                                              spreadRadius: 0,
                                                            ),
                                                          ],
                                                        ),
                                                        child: Text(
                                                          word,
                                                          style: TextStyle(
                                                            fontSize: scaler.f(
                                                              17,
                                                            ),
                                                            color:
                                                                _getWordColor(
                                                                  word,
                                                                  index,
                                                                ),
                                                            fontWeight:
                                                                _showResult
                                                                    ? FontWeight
                                                                        .w600
                                                                    : FontWeight
                                                                        .normal,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                );
                                              })
                                              .toList(),
                                    ),
                                ],
                              ),
                            ),
                          // Hide answer section when flamingo animation is playing
                          if (!(showFlamingo && !flamingoAnimationComplete))
                            Expanded(
                              child: Container(
                                width: double.infinity,
                                padding: EdgeInsets.only(
                                  left: scaler.s(20),
                                  right: scaler.s(20),
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      _showResult
                                          ? (_answerCorrect
                                              ? const Color(0xFFE7F8F0)
                                              : const Color(0xFFFFF4F4))
                                          : const Color(
                                            0xFFC2E6FE,
                                          ), // Changed to new blue color
                                  borderRadius: BorderRadius.only(
                                    topLeft: Radius.circular(
                                      scaler.r(40),
                                    ), // 40px as shown in design
                                    topRight: Radius.circular(
                                      scaler.r(40),
                                    ), // 40px as shown in design
                                    bottomLeft: Radius.circular(scaler.r(12)),
                                    bottomRight: Radius.circular(scaler.r(12)),
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    if (_showResult) ...[
                                      Expanded(
                                        child: Center(
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              SizedBox(
                                                width: scaler.w(
                                                  70,
                                                ), // Reduced by 10%
                                                height: scaler.h(
                                                  70,
                                                ), // Reduced by 10%
                                                child: Lottie.asset(
                                                  _answerCorrect
                                                      ? 'assets/animations/confirm.json'
                                                      : 'assets/animations/wrong.json',
                                                  key: ValueKey(_animationKey),
                                                  repeat: false,
                                                ),
                                              ),
                                              SizedBox(height: scaler.h(16)),
                                              Text(
                                                _answerCorrect
                                                    ? correctOrder.join(' ')
                                                    : "Incorrect",
                                                style: TextStyle(
                                                  fontSize: scaler.f(22),
                                                  fontWeight: FontWeight.w600,
                                                  color:
                                                      _answerCorrect
                                                          ? Colors.green
                                                          : Colors.red,
                                                ),
                                                textAlign: TextAlign.center,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ] else ...[
                                      Expanded(
                                        child: Container(
                                          padding: EdgeInsets.all(scaler.s(16)),
                                          child: Column(
                                            children: [
                                              Expanded(
                                                child: Center(
                                                  child: Column(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    children: [
                                                      Text(
                                                        "Select here",
                                                        style: TextStyle(
                                                          fontSize: scaler.f(
                                                            16,
                                                          ),
                                                          color:
                                                              Colors.grey[600],
                                                          fontStyle:
                                                              FontStyle.italic,
                                                        ),
                                                      ),
                                                      SizedBox(
                                                        height: scaler.h(15),
                                                      ),
                                                      if (draggableWords.any(
                                                        (wordData) =>
                                                            !wordData['isPlaced'],
                                                      ))
                                                        Wrap(
                                                          alignment:
                                                              WrapAlignment
                                                                  .center,
                                                          crossAxisAlignment:
                                                              WrapCrossAlignment
                                                                  .center,
                                                          children:
                                                              draggableWords
                                                                  .where(
                                                                    (
                                                                      wordData,
                                                                    ) =>
                                                                        !wordData['isPlaced'],
                                                                  )
                                                                  .map(
                                                                    (
                                                                      wordData,
                                                                    ) => _buildClickableWord(
                                                                      wordData,
                                                                    ),
                                                                  )
                                                                  .toList(),
                                                        ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
          ),
        ),
      ),
    );

    return isMixMode ? child : StreakCelebrationOverlay(child: child);
  }
}
