import 'package:mingo_games/widgets/congrats_overlay.dart';
import 'dart:async';
import 'dart:math';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/core/services/streak_service.dart';
import 'package:mingo_games/widgets/streak_celebration_overlay.dart';
import 'package:mingo_games/widgets/flamingo_overlay.dart';
import 'package:mingo_games/utils/sound_service.dart';
import 'package:mingo_games/widgets/mixins/flamingo_mix_mode_mixin.dart';
import 'package:mingo_games/widgets/custom_close_button.dart';
import '../model/listen_and_build_sentence_model.dart';
import '../repository/listen_and_build_sentence_repository.dart';
import '../utils/listen_and_build_sentence_helper.dart';
import '../services/listen_and_build_sentence_data_service.dart';
import '../services/audio_service.dart';
import '../mix/listen_and_build_sentence_mix_adapter.dart';

final List<Map<String, dynamic>> translationList = [
  {
    'english': 'They work here',
    'vietnamese': ['Há»', 'lÃ m viá»‡c', 'á»Ÿ Ä‘Ã¢y'],
    'correctOrder': ['Há»', 'lÃ m viá»‡c', 'á»Ÿ Ä‘Ã¢y'],
  },
  {
    'english': 'I love you',
    'vietnamese': ['TÃ´i', 'yÃªu', 'báº¡n'],
    'correctOrder': ['TÃ´i', 'yÃªu', 'báº¡n'],
  },
  {
    'english': 'Good morning',
    'vietnamese': ['ChÃ o', 'buá»•i sÃ¡ng'],
    'correctOrder': ['ChÃ o', 'buá»•i sÃ¡ng'],
  },
  {
    'english': 'How are you?',
    'vietnamese': ['Báº¡n', 'cÃ³', 'khá»e', 'khÃ´ng?'],
    'correctOrder': ['Báº¡n', 'cÃ³', 'khá»e', 'khÃ´ng?'],
  },
  {
    'english': 'See you later',
    'vietnamese': ['Háº¹n', 'gáº·p láº¡i', 'sau'],
    'correctOrder': ['Háº¹n', 'gáº·p láº¡i', 'sau'],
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

class ListenAndBuildSentenceScreen extends StatelessWidget {
  final Map<String, dynamic>? gameData;
  final VoidCallback? onComplete;
  final bool hideAppBar;
  final bool isVisible;
  final String? title;

  const ListenAndBuildSentenceScreen({
    super.key,
    this.gameData,
    this.onComplete,
    this.hideAppBar = false,
    this.isVisible = true,
    this.title,
  });

  @override
  Widget build(BuildContext context) {
    return _ListenAndBuildSentenceView(
      gameData: gameData,
      onComplete: onComplete,
      hideAppBar: hideAppBar,
      isVisible: isVisible,
      title: title,
    );
  }
}

class _ListenAndBuildSentenceView extends StatefulWidget {
  const _ListenAndBuildSentenceView({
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
  State<_ListenAndBuildSentenceView> createState() =>
      _ListenAndBuildSentenceViewState();
}

class _ListenAndBuildSentenceViewState
    extends State<_ListenAndBuildSentenceView>
    with
        TickerProviderStateMixin,
        FlamingoMixModeMixin<_ListenAndBuildSentenceView> {
  final ListenAndBuildSentenceAudioService _audio =
      ListenAndBuildSentenceAudioService();
  final StreakService _streakService = StreakService();
  late final FlutterTts _flutterTts;
  late ScreenScaler scaler;
  final ListenAndBuildSentenceRepository _repository =
      ListenAndBuildSentenceRepository();

  @override
  bool get isVisible => widget.isVisible;

  @override
  bool get isMixMode => widget.gameData != null;

  List<ListenAndBuildSentenceItem> _gameItems = [];
  bool _isLoadingGames = true;
  String? _errorMessage;
  int _currentGameIndex = 0;
  bool _isLoadingMore = false;

  final ListenAndBuildSentenceDataService _dataService =
      ListenAndBuildSentenceDataService();

  String englishSentence = '';
  late List<Map<String, dynamic>> draggableWords;
  late List<String> placedWords;
  late List<int?> placedWordIds;
  late List<String> correctOrder;
  bool _answerCorrect = false;
  bool _showResult = false;
  bool _showCongratsOverlay = false;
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
    if (widget.gameData != null) {
      try {
        final adapter = ListenAndBuildSentenceMixAdapter(
          gameData: widget.gameData,
        );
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

      final items = await _repository.getListenAndBuildSentenceItems();
      final validItems = ListenAndBuildSentenceHelper.filterValidItems(items);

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
    if (!isMixMode) {
      SoundService.stop();
    }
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
    if (!widget.isVisible || !mounted || englishSentence.isEmpty) {
      return;
    }

    String? audioUrl;
    if (_gameItems.isNotEmpty &&
        _currentGameIndex < _gameItems.length &&
        _gameItems[_currentGameIndex].audio != null &&
        _gameItems[_currentGameIndex].audio!.isNotEmpty) {
      audioUrl = _gameItems[_currentGameIndex].audio!;
    }

    if (audioUrl != null) {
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

        final shuffledWords = ListenAndBuildSentenceHelper.shuffleWords(
          vietnameseWords,
        );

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
        final shuffledWords = ListenAndBuildSentenceHelper.shuffleWords(
          vietnameseWords,
        );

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
    });

    _answerCorrect = false;
    _showResult = false;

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
      // Náº¿u á»Ÿ cháº¿ Ä‘á»™ Mix Mode (cÃ³ gameData vÃ  onComplete), gá»i callback chuyá»ƒn mÃ n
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

    final double targetScale = startMetrics.size.width > 0
        ? endMetrics.size.width / startMetrics.size.width
        : 1.0;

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
      begin: isReturn ? targetScale : 1.0,
      end: isReturn ? 1.0 : targetScale,
    ).animate(CurvedAnimation(parent: controller, curve: Curves.easeInOutCubic));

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
                child: _buildWordChipContent(word, isBlue: !isReturn),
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

  Widget _buildWordChipContent(String word, {bool isBlue = false}) {
    return Container(
      constraints: BoxConstraints(
        minWidth: scaler.w(64),
        minHeight: scaler.h(58),
        maxWidth: scaler.w(160),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: scaler.s(24),
        vertical: scaler.s(16),
      ),
      decoration: BoxDecoration(
        color: isBlue ? const Color(0xFF0098FA) : Colors.white,
        borderRadius: BorderRadius.circular(scaler.r(50)),
        boxShadow: [
          isBlue
              ? BoxShadow(
                color: Colors.black.withValues(alpha: 0.1),
                offset: const Offset(0, 2),
                blurRadius: 4,
              )
              : const BoxShadow(
                color: Color(0xFF0098FA),
                offset: Offset(0, 5.27),
                blurRadius: 0,
                spreadRadius: 0,
              ),
        ],
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          word,
          maxLines: 1,
          style: TextStyle(
            fontSize: scaler.f(26),
            color: isBlue ? Colors.white : const Color(0xFF0081D5),
            fontWeight: isBlue ? FontWeight.w700 : FontWeight.w800,
          ),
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

  Color _getContainerColor(String word, int index) {
    if (!_showResult) {
      return const Color(0xFF0098FA);
    }

    if (_answerCorrect) {
      return const Color(0xFF3DC485);
    } else {
      if (index < correctOrder.length && word == correctOrder[index]) {
        return const Color(0xFF3DC485);
      } else {
        return const Color(0xFFE05348);
      }
    }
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

  Widget _buildPlacedWordChip(String word, int index) {
    final GlobalKey slotKey = _slotKeys.putIfAbsent(index, () => GlobalKey());
    final bool isAnim = _animatingSlots.contains(index);

    return SizedBox(
      key: slotKey,
      child: GestureDetector(
        onTap:
            (_showResult || isAnim) ? null : () => _handlePlacedWordTap(index),
        child: Opacity(
          opacity: isAnim ? 0.0 : 1.0,
          child: Container(
            constraints: BoxConstraints(
              minWidth: scaler.w(64),
              minHeight: scaler.h(58),
              maxWidth: scaler.w(160),
            ),
            padding: EdgeInsets.symmetric(
              horizontal: scaler.s(24),
              vertical: scaler.s(16),
            ),
            decoration: BoxDecoration(
              color: _getContainerColor(word, index),
              borderRadius: BorderRadius.circular(scaler.r(50)),
              boxShadow: [
                BoxShadow(
                  color:
                      _showResult
                          ? const Color(0xFFC2E6FE)
                          : Colors.black.withValues(alpha: 0.08),
                  offset:
                      _showResult ? const Offset(0, 5.27) : const Offset(0, 2),
                  blurRadius: _showResult ? 0 : 4,
                ),
              ],
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                word,
                maxLines: 1,
                style: TextStyle(
                  fontSize: scaler.f(26),
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPlacedWordsRow() {
    final entries = placedWords.asMap().entries.where(
      (entry) => entry.value.isNotEmpty,
    );
    final children = <Widget>[];

    for (final entry in entries) {
      if (children.isNotEmpty) {
        children.add(SizedBox(width: scaler.w(10)));
      }
      children.add(_buildPlacedWordChip(entry.value, entry.key));
    }

    if (children.isEmpty) {
      return const SizedBox.shrink();
    }

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(mainAxisSize: MainAxisSize.min, children: children),
    );
  }

  Future<void> _checkAnswer() async {
    if (placedWords.every((word) => word.isNotEmpty)) {
      final isCorrect = placedWords.join(' ') == correctOrder.join(' ');
      setState(() {
        _answerCorrect = isCorrect;
        _showResult = true;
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

            _animatingSlots.clear();
          });
          _cancelAllFlights();
        }
      }
    }
  }

  @override
  void didUpdateWidget(_ListenAndBuildSentenceView oldWidget) {
    super.didUpdateWidget(oldWidget);
    handleVisibilityChange(oldWidget.isVisible, widget.isVisible);

    // Khi mÃ n hÃ¬nh trá»Ÿ nÃªn visible vÃ  Ä‘Ã£ từng hiện Flamingo rồi (hoặc ko có flamingo)
    if (!oldWidget.isVisible && widget.isVisible && hasShownFlamingo) {
      _speakSentence();
    }

    // Khi mÃ n hÃ¬nh biáº¿n máº¥t (lÃªn background), dá»«ng má» i Ã¢m thanh
    if (oldWidget.isVisible && !widget.isVisible) {
      _audio.stop();
      _flutterTts.stop();
      SoundService.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    scaler = ScreenScaler(context);
    final isMixMode = widget.isVisible == false;

    final Widget child = CongratsOverlay(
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
        soundAssetPath: 'assets/sounds/listen-and-build-sentence.mp3',
        show: showFlamingo,
        onAnimationComplete: () {
          handleFlamingoAnimationComplete();
          if (mounted && !_showResult && widget.isVisible) {
            _speakSentence();
          }
        },
        child: Scaffold(
          backgroundColor: Colors.white,
          extendBody: true,
          extendBodyBehindAppBar: false,
          appBar:
              widget.hideAppBar || isMixMode
                  ? null
                  : AppBar(
                    automaticallyImplyLeading: false,
                    centerTitle: true,
                    title: Text(
                      widget.title ?? 'Listen and Build Sentence',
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
          body: Stack(
            children: [
              Positioned.fill(
                child: SvgPicture.asset(
                  'assets/images/word-scramble/bg_scramble_1.svg',
                  fit: BoxFit.cover,
                ),
              ),
              SafeArea(
                bottom: false,
                child:
                    _isLoadingGames
                        ? _buildLoadingState()
                        : (_errorMessage != null && _gameItems.isEmpty)
                        ? _buildErrorState()
                        : LayoutBuilder(
                          builder: (context, constraints) {
                            final double totalH = constraints.maxHeight;
                            // Container A takes ~48% of the space, B fills rest
                            final double containerAHeight = totalH * 0.48;
                            final double overlapH = scaler.h(24);
                            final double hPad = scaler.w(16);
                            final double vPad = scaler.h(16);

                            return Stack(
                              clipBehavior: Clip.none,
                              children: [
                                // ── Container B (behind — transparent, inset, no blur) ──
                                if (!(showFlamingo &&
                                    !flamingoAnimationComplete))
                                  Positioned(
                                    top: vPad + containerAHeight - overlapH,
                                    // Inset: 24px narrower each side than Container A
                                    left: hPad + scaler.w(12),
                                    right: hPad + scaler.w(12),
                                    bottom:
                                        vPad +
                                        scaler.h(
                                          80,
                                        ), // Tăng khoảng trống đáy thêm 1 đoạn nữa
                                    child: Container(
                                      decoration: BoxDecoration(
                                        // Transparent so bg image shows through
                                        color: const Color(
                                          0xFF93D4F5,
                                        ).withOpacity(0.35),
                                        borderRadius: BorderRadius.only(
                                          bottomLeft: Radius.circular(
                                            scaler.r(24),
                                          ),
                                          bottomRight: Radius.circular(
                                            scaler.r(24),
                                          ),
                                        ),
                                      ),
                                      padding: EdgeInsets.fromLTRB(
                                        scaler.w(12),
                                        overlapH + scaler.h(12),
                                        scaler.w(12),
                                        scaler.h(16),
                                      ),
                                      child: LayoutBuilder(
                                        builder: (context, constraints) {
                                          return Center(
                                            child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: SizedBox(
                                                width: constraints.maxWidth,
                                                child: Column(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Text(
                                                      'Select here',
                                                      style: TextStyle(
                                                        fontSize: scaler.f(14),
                                                        color: const Color(
                                                          0xFF0081D5,
                                                        ),
                                                        fontWeight:
                                                            FontWeight.w500,
                                                      ),
                                                    ),
                                                    SizedBox(
                                                      height: scaler.h(12),
                                                    ),
                                                    Wrap(
                                                      alignment:
                                                          WrapAlignment.center,
                                                      spacing: scaler.w(10),
                                                      runSpacing: scaler.h(10),
                                                      children:
                                                          draggableWords
                                                              .where(
                                                                (wordData) =>
                                                                    !wordData['isPlaced'],
                                                              )
                                                              .map(
                                                                (wordData) =>
                                                                    _buildClickableWord(
                                                                      wordData,
                                                                    ),
                                                              )
                                                              .toList(),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ),

                                // ── Container A (front, with border, higher z-index) ──
                                Positioned(
                                  top: vPad,
                                  left: hPad,
                                  right: hPad,
                                  height: containerAHeight,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE6F5FF),
                                      borderRadius: BorderRadius.circular(
                                        scaler.r(24),
                                      ),
                                      border: Border.all(
                                        color: const Color(0xFF91D3FD),
                                        width: 4,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(
                                            0xFF94D4FF,
                                          ).withValues(alpha: 0.54),
                                          blurRadius: 0,
                                          spreadRadius: 0,
                                          offset: const Offset(0, 9),
                                        ),
                                      ],
                                    ),
                                    padding: EdgeInsets.all(scaler.s(16)),
                                    child: Stack(
                                      children: [
                                        // Clouds
                                        Positioned(
                                          top: scaler.h(10),
                                          left: scaler.w(20),
                                          child: Opacity(
                                            opacity: 0.9,
                                            child: SvgPicture.asset(
                                              'assets/images/cloud4.svg',
                                              width: scaler.w(80),
                                            ),
                                          ),
                                        ),
                                        Positioned(
                                          top: scaler.h(12),
                                          right: scaler.w(10),
                                          child: Opacity(
                                            opacity: 0.9,
                                            child: SvgPicture.asset(
                                              'assets/images/cloud3.svg',
                                              width: scaler.w(60),
                                            ),
                                          ),
                                        ),
                                        // Main content
                                        Positioned.fill(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.center,
                                            children: [
                                              // Speaker icon — centered at top, circular like Word Scramble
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
                                                        _speakSentence();
                                                      }
                                                    },
                                                    child: Container(
                                                      padding: EdgeInsets.all(
                                                        scaler.s(16),
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: Colors.white,
                                                        shape: BoxShape.circle,
                                                        boxShadow: [
                                                          BoxShadow(
                                                            color: Colors.black
                                                                .withValues(
                                                                  alpha: 0.06,
                                                                ),
                                                            blurRadius: 4,
                                                            offset:
                                                                const Offset(
                                                                  0,
                                                                  3,
                                                                ),
                                                          ),
                                                        ],
                                                      ),
                                                      child: SvgPicture.asset(
                                                        'assets/images/volume-custom.svg',
                                                        width: scaler.s(32),
                                                        height: scaler.s(32),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),

                                              SizedBox(height: scaler.h(16)),

                                              // Placed word chips
                                              if (!(showFlamingo &&
                                                  !flamingoAnimationComplete))
                                                Flexible(
                                                  child: LayoutBuilder(
                                                    builder: (
                                                      context,
                                                      constraints,
                                                    ) {
                                                      return SizedBox(
                                                        width:
                                                            constraints
                                                                .maxWidth,
                                                        child: Center(
                                                          child:
                                                              _buildPlacedWordsRow(),
                                                        ),
                                                      );
                                                    },
                                                  ),
                                                ),

                                              // Result feedback
                                              if (_showResult &&
                                                  !_animatingSlots.contains(
                                                    1,
                                                  )) ...[
                                                SizedBox(height: scaler.h(14)),
                                                Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    Container(
                                                      padding: EdgeInsets.all(
                                                        scaler.s(2),
                                                      ),
                                                      decoration: BoxDecoration(
                                                        shape: BoxShape.circle,
                                                        color:
                                                            _answerCorrect
                                                                ? const Color(
                                                                  0xFFA3F368,
                                                                )
                                                                : const Color(
                                                                  0xFFE05348,
                                                                ),
                                                      ),
                                                      child: Icon(
                                                        _answerCorrect
                                                            ? Icons.check
                                                            : Icons.close,
                                                        color:
                                                            _answerCorrect
                                                                ? const Color(
                                                                  0xFF199219,
                                                                )
                                                                : Colors.white,
                                                        size: scaler.s(18),
                                                      ),
                                                    ),
                                                    SizedBox(
                                                      width: scaler.w(8),
                                                    ),
                                                    Text(
                                                      _answerCorrect
                                                          ? 'Correct'
                                                          : 'Incorrect',
                                                      style: TextStyle(
                                                        fontSize: scaler.f(18),
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        color:
                                                            _answerCorrect
                                                                ? const Color(
                                                                  0xFF12B76A,
                                                                )
                                                                : const Color(
                                                                  0xFFE05348,
                                                                ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
              ), // SafeArea end
            ], // Stack (body) children end
          ), // Stack (body) end
        ), // Scaffold end
      ), // FlamingoOverlay end
    ); // CongratsOverlay end

    return isMixMode ? child : StreakCelebrationOverlay(child: child);
  }
}
