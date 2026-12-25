import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:mingo_games/web/net_image.dart';
import 'package:mingo_games/l10n/l10n_extension.dart';
import '../services/audio_service.dart';
import '../services/image_preload_service.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:mingo_games/features/wordgame/repository/wordgame_repository.dart';
import 'package:mingo_games/features/wordgame/model/wordgame_model.dart';
import 'package:mingo_games/features/wordgame/utils/wordgame_helper.dart';
import 'package:mingo_games/features/wordgame/mix/word_game_mix_adapter.dart';
import 'package:mingo_games/core/services/streak_service.dart';
import 'package:mingo_games/widgets/streak_celebration_overlay.dart';
import 'package:mingo_games/widgets/flamingo_overlay.dart';
import 'package:mingo_games/widgets/congrats_overlay.dart';
import 'package:mingo_games/utils/sound_service.dart';
import 'package:mingo_games/widgets/mixins/flamingo_mix_mode_mixin.dart';
import 'package:mingo_games/widgets/custom_close_button.dart';

// Custom painter for dashed circle
class DashedCirclePainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double dashWidth;
  final double dashSpace;

  DashedCirclePainter({
    required this.color,
    required this.strokeWidth,
    required this.dashWidth,
    required this.dashSpace,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = color
          ..strokeWidth = strokeWidth
          ..style = PaintingStyle.stroke;

    final radius = (size.width - strokeWidth) / 2;
    final center = Offset(size.width / 2, size.height / 2);
    final circumference = 2 * pi * radius;
    final dashCount = circumference / (dashWidth + dashSpace);

    for (int i = 0; i < dashCount; i++) {
      final startAngle = (i * 2 * pi) / dashCount;
      final sweepAngle = (dashWidth * 2 * pi) / circumference;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweepAngle,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}

// Custom painter for dashed rounded rectangle border
class DashedRectPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double dashWidth;
  final double dashSpace;
  final double radius;

  DashedRectPainter({
    required this.color,
    required this.strokeWidth,
    required this.dashWidth,
    required this.dashSpace,
    this.radius = 12,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = color
          ..strokeWidth = strokeWidth
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round;

    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        strokeWidth / 2,
        strokeWidth / 2,
        size.width - strokeWidth,
        size.height - strokeWidth,
      ),
      Radius.circular(radius),
    );

    final path = Path()..addRRect(rrect);
    final pathMetrics = path.computeMetrics();

    for (final metric in pathMetrics) {
      double distance = 0;
      bool draw = true;
      while (distance < metric.length) {
        final segmentLength = draw ? dashWidth : dashSpace;
        final end = (distance + segmentLength).clamp(0.0, metric.length);
        if (draw) {
          canvas.drawPath(metric.extractPath(distance, end), paint);
        }
        distance += segmentLength;
        draw = !draw;
      }
    }
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}

class _WidgetMetrics {
  const _WidgetMetrics({required this.offset, required this.size});

  final Offset offset;
  final Size size;
}

class _ActiveAnimation {
  const _ActiveAnimation({
    required this.slotIndex,
    this.letterData,
    required this.isReturn,
  });

  final int slotIndex;
  final Map<String, dynamic>? letterData;
  final bool isReturn;
}

class _LetterLayoutMetrics {
  const _LetterLayoutMetrics({required this.itemSize, required this.spacing});

  final double itemSize;
  final double spacing;
}

class _WordLetterRows {
  const _WordLetterRows({required this.rows});

  final List<List<Map<String, dynamic>>> rows;
}

final List<Map<String, String>> wordList = [
  {'word': 'RABBITTTT', 'imagePath': 'assets/images/word-scramble/rabit.png'},
  {'word': 'TIGER', 'imagePath': 'assets/images/word-scramble/tiger.png'},
  {'word': 'BIRD', 'imagePath': 'assets/images/word-scramble/bird.png'},
  {'word': 'DOG', 'imagePath': 'assets/images/word-scramble/dog.png'},
  {'word': 'POLICE', 'imagePath': 'assets/images/word-scramble/police.png'},
  {'word': 'SCHOOL', 'imagePath': 'assets/images/word-scramble/school.png'},
];

class WordGameScreen extends StatefulWidget {
  const WordGameScreen({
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
  State<WordGameScreen> createState() => _WordGameScreenState();
}

class _WordGameScreenState extends State<WordGameScreen>
    with TickerProviderStateMixin, FlamingoMixModeMixin<WordGameScreen> {
  final WordGameAudioService _audio = WordGameAudioService();
  final StreakService _streakService = StreakService();
  late final FlutterTts _flutterTts;
  late ScreenScaler scaler;
  final WordgameRepository _repository = WordgameRepository();

  @override
  bool get isVisible => widget.isVisible;

  @override
  bool get isMixMode => widget.gameData != null;

  // API-related state
  List<WordGameItem> _gameItems = [];
  bool _isLoadingGames = true;
  String? _errorMessage;
  int _currentGameIndex = 0;
  bool _isLoadingMore = false;

  // Image preloading
  final WordGameImagePreloadService _preloadService =
      WordGameImagePreloadService();
  Set<String> get _preloadedImages => _preloadService.preloadedImages;
  static const int _preloadImageCount = 10;
  int _lastPreloadedIndex = 0; // Track last preloaded item index in _gameItems

  String secretWord = '';
  String secretWordNoSpaces = '';
  String currentImagePath = '';
  late List<Map<String, dynamic>> draggableLetters;
  late Map<int, String> placedLetters;
  late Map<int, int> placedLetterIds;
  bool _answerCorrect = false;
  bool _showResult = false;
  bool showCongratsOverlay = false;
  String _animationKey = '';
  final Map<int, GlobalKey> _letterKeys = <int, GlobalKey>{};
  final Map<int, GlobalKey> _slotKeys = <int, GlobalKey>{};
  final Set<int> _animatingSlots = <int>{};
  AnimationController? _fallAnimationController;
  OverlayEntry? _fallOverlayEntry;
  int? _currentAnimatingSlot;
  _ActiveAnimation? _activeAnimation;

  bool get _isMixMode => widget.gameData != null;

  @override
  void initState() {
    super.initState();
    _audio.initialize();
    _flutterTts = FlutterTts();
    _initTts();
    draggableLetters = <Map<String, dynamic>>[];
    placedLetters = <int, String>{};
    placedLetterIds = <int, int>{};
    _animationKey = DateTime.now().millisecondsSinceEpoch.toString();
    _loadGameItems();
  }

  Future<void> _loadGameItems() async {
    if (_isMixMode && widget.gameData != null) {
      try {
        final adapter = WordGameMixAdapter(gameData: widget.gameData);
        final items = adapter.parseQuestions();

        if (items.isEmpty) {
          setState(() {
            _errorMessage = 'Invalid game data';
            _isLoadingGames = false;
          });
          return;
        }

        setState(() {
          _gameItems = items;
          _isLoadingGames = false;
          _errorMessage = null;
          _currentGameIndex = 0;
          _lastPreloadedIndex = 0;
        });
        if (!_isMixMode) {
          _streakService.startSession(totalTargets: items.length);
        }
        _startNewGame();
      } catch (e) {
        setState(() {
          _errorMessage = 'Invalid game data';
          _isLoadingGames = false;
        });
      }
      return;
    }

    setState(() {
      _isLoadingGames = true;
      _errorMessage = null;
    });

    try {
      if (_preloadService.cachedItems.isNotEmpty) {
        debugPrint(
          'Using cached items from preload service (${_preloadService.cachedItems.length} items)',
        );
        setState(() {
          _gameItems = _preloadService.cachedItems;
          _isLoadingGames = false;
          _currentGameIndex = 0;
          _lastPreloadedIndex = 10;
          _startNewGame();
        });
        if (_gameItems.isNotEmpty && !_isMixMode) {
          _streakService.startSession(totalTargets: _gameItems.length);
        }
        _preloadImages();
        return;
      }

      debugPrint('Fetching items from API...');
      final items = await _repository.getWordGameItems(
        startRecord: 0,
        pageSize: 40,
      );

      final validItems = WordGameHelper.filterValidItems(items);

      if (mounted) {
        setState(() {
          final shuffledItems = List<WordGameItem>.from(validItems)..shuffle();
          _gameItems = shuffledItems;
          _isLoadingGames = false;

          if (shuffledItems.isEmpty) {
            _errorMessage = 'No valid games found';
          } else {
            _currentGameIndex = 0;
            _lastPreloadedIndex = 0;
            _startNewGame();
          }
        });
        if (_gameItems.isNotEmpty && !_isMixMode) {
          _streakService.startSession(totalTargets: _gameItems.length);
        }

        if (validItems.isNotEmpty) {
          await _preloadImages();
          _lastPreloadedIndex = _preloadImageCount;
        }
      }
    } catch (e) {
      debugPrint('Error loading games: $e');
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to load games. Please check your connection.';
          _isLoadingGames = false;
        });
      }
    }
  }

  void _initTts() async {
    await _flutterTts.setLanguage('en-US');
    await _flutterTts.setSpeechRate(0.8);
    await _flutterTts.setVolume(1.0);
    await _flutterTts.setPitch(1.0);
  }

  Future<void> _preloadImages() async {
    if (_isMixMode) return;
    if (_gameItems.isEmpty) return;

    if (_preloadService.hasPreloaded) {
      debugPrint(
        'WordGame images already preloaded from Home Screen (${_preloadedImages.length} images)',
      );
      return;
    }

    debugPrint('Preloading images from WordGameScreen...');
    final itemsToPreload = _gameItems.take(_preloadImageCount).toList();

    for (final item in itemsToPreload) {
      if (item.sample != null &&
          item.sample!.isNotEmpty &&
          !_preloadService.isImagePreloaded(item.sample!)) {
        try {
          if (!mounted) return;
          await precacheImage(
            CachedNetworkImageProvider(item.sample!),
            context,
          );
          debugPrint('Preloaded image: ${item.sample}');
        } catch (e) {
          debugPrint('Failed to preload image ${item.sample}: $e');
        }
      }
    }
  }

  void _preloadNextBatch() {
    if (_isMixMode) return;
    final needPreload = _currentGameIndex >= (_lastPreloadedIndex - 5);

    if (!needPreload || _lastPreloadedIndex >= _gameItems.length) {
      return;
    }

    final startIndex = _lastPreloadedIndex;
    final endIndex = (startIndex + _preloadImageCount).clamp(
      0,
      _gameItems.length,
    );

    debugPrint(
      'Preloading images ${startIndex + 1}-$endIndex (current: ${_currentGameIndex + 1})',
    );

    Future.microtask(() async {
      for (int i = startIndex; i < endIndex; i++) {
        if (i < _gameItems.length) {
          final item = _gameItems[i];
          if (item.sample != null &&
              item.sample!.isNotEmpty &&
              !_preloadService.isImagePreloaded(item.sample!)) {
            try {
              if (!mounted) return;
              await precacheImage(
                CachedNetworkImageProvider(item.sample!),
                context,
              );
              debugPrint('Preloaded image [${i + 1}]: ${item.sample}');
            } catch (e) {
              debugPrint('Failed to preload image [${i + 1}]: $e');
            }
          }
        }
      }
      _lastPreloadedIndex = endIndex;
      debugPrint('Updated _lastPreloadedIndex to $_lastPreloadedIndex');
    });
  }

  void _loadMoreItemsIfNeeded() {
    if (_isMixMode) return;
    final threshold = (_gameItems.length * 0.75).floor();
    if (_currentGameIndex >= threshold &&
        !_isLoadingMore &&
        _gameItems.isNotEmpty) {
      debugPrint(
        'Reached 75% (item ${_currentGameIndex + 1}/${_gameItems.length}). Loading more items...',
      );
      _loadMoreItems();
    }
  }

  Future<void> _loadMoreItems() async {
    if (_isMixMode) return;
    if (_isLoadingMore) return;
    setState(() {
      _isLoadingMore = true;
    });

    try {
      await _preloadService.loadMoreItems();

      if (mounted) {
        setState(() {
          _gameItems = _preloadService.cachedItems;
          _isLoadingMore = false;
        });
        if (_gameItems.isNotEmpty) {
          _streakService.updateTotalTargets(_gameItems.length);
        }
        debugPrint(
          'Updated items from service. Total: ${_gameItems.length}, Last preloaded: $_lastPreloadedIndex',
        );
      }
    } catch (e) {
      debugPrint('Error loading more items: $e');
      if (mounted) {
        setState(() {
          _isLoadingMore = false;
        });
      }
    }
  }

  // Speak the secret word
  Future<void> _speakWord() async {
    if (secretWord.isNotEmpty) {
      if (_gameItems.isNotEmpty &&
          _currentGameIndex < _gameItems.length &&
          _gameItems[_currentGameIndex].audio != null &&
          _gameItems[_currentGameIndex].audio!.isNotEmpty) {
        try {
          final audioUrl = _gameItems[_currentGameIndex].audio!;
          await _audio.playWordAudio(audioUrl);
          return;
        } catch (e) {
          debugPrint('Error playing audio from URL: $e');
        }
      }
      await _flutterTts.speak(secretWord);
      // Wait for TTS to complete
      await _flutterTts.awaitSpeakCompletion(true);
    }
  }

  void _startNewGame() {
    _createNewWord();
  }

  void _createNewWord() {
    _animatingSlots.clear();
    _removeFallOverlay(forceReleaseLetter: true);
    setState(() {
      if (_gameItems.isNotEmpty && _currentGameIndex < _gameItems.length) {
        final currentItem = _gameItems[_currentGameIndex];
        secretWord = currentItem.word.trim().toUpperCase();
        secretWordNoSpaces = secretWord.replaceAll(' ', '');
        currentImagePath = currentItem.sample ?? '';
      } else {
        final Random random = Random();
        final oldWord = secretWord;

        Map<String, String> wordData;
        if (oldWord.isEmpty) {
          wordData = wordList[random.nextInt(wordList.length)];
        } else {
          do {
            wordData = wordList[random.nextInt(wordList.length)];
          } while (wordData['word'] == oldWord && wordList.length > 1);
        }

        secretWord = wordData['word']!.trim().toUpperCase();
        secretWordNoSpaces = secretWord.replaceAll(' ', '');
        currentImagePath = wordData['imagePath']!;
      }

      draggableLetters = <Map<String, dynamic>>[];
      for (int i = 0; i < secretWordNoSpaces.length; i++) {
        draggableLetters.add({
          'letter': secretWordNoSpaces[i],
          'id': i,
          'isPlaced': false,
          'isReturning': false,
          'placedInSlot': null,
        });
      }

      bool isSameAsOriginal = true;
      int shuffleAttempts = 0;
      const maxShuffleAttempts = 100;

      while (isSameAsOriginal && shuffleAttempts < maxShuffleAttempts) {
        draggableLetters.shuffle();

        isSameAsOriginal = true;
        for (int i = 0; i < draggableLetters.length; i++) {
          if (draggableLetters[i]['letter'] != secretWordNoSpaces[i]) {
            isSameAsOriginal = false;
            break;
          }
        }
        shuffleAttempts++;
      }

      if (isSameAsOriginal && draggableLetters.length >= 2) {
        final temp = draggableLetters[0];
        draggableLetters[0] = draggableLetters[1];
        draggableLetters[1] = temp;
      }

      placedLetters.clear();
      placedLetterIds.clear();

      for (int i = 0; i < secretWordNoSpaces.length; i++) {
        placedLetters[i] = '';
        placedLetterIds[i] = -1;
      }

      _answerCorrect = false;
      _showResult = false;
      _animationKey = DateTime.now().millisecondsSinceEpoch.toString();
    });
  }

  _WidgetMetrics? _measureWidget(GlobalKey? key) {
    if (key == null) return null;
    final BuildContext? targetContext = key.currentContext;
    if (targetContext == null) return null;
    final RenderObject? renderObject = targetContext.findRenderObject();
    if (renderObject is! RenderBox) return null;
    if (!renderObject.hasSize) return null;
    final Offset offset = renderObject.localToGlobal(Offset.zero);
    return _WidgetMetrics(offset: offset, size: renderObject.size);
  }

  Map<String, dynamic>? _getLetterDataById(int? letterId) {
    if (letterId == null || letterId < 0) {
      return null;
    }
    for (final data in draggableLetters) {
      if (data['id'] == letterId) {
        return data;
      }
    }
    return null;
  }

  Map<String, dynamic>? _getLetterDataBySlot(int slotIndex) {
    for (final data in draggableLetters) {
      if (data['placedInSlot'] == slotIndex) {
        return data;
      }
    }
    return null;
  }

  void _returnLetterFromSlot(int slotIndex, {bool animate = true}) {
    final String letter = placedLetters[slotIndex] ?? '';
    final int? letterId = placedLetterIds[slotIndex];
    
    Map<String, dynamic>? letterData;
    if (letterId != null && letterId >= 0) {
      letterData = _getLetterDataById(letterId);
    }
    if (letterData == null && letter.isNotEmpty) {
      for (final d in draggableLetters) {
        if (d['letter'] == letter && d['isPlaced'] == true) {
          letterData = d;
          break;
        }
      }
    }

    final bool canAnimate =
        animate && letterData != null && letter.isNotEmpty && mounted;
    final GlobalKey? slotKeyRef = canAnimate ? _slotKeys[slotIndex] : null;
    final GlobalKey? letterKeyRef =
        canAnimate && letterId != null && letterId >= 0
            ? _letterKeys[letterId]
            : null;
    final _WidgetMetrics? startMetrics =
        canAnimate ? _measureWidget(slotKeyRef) : null;
    final _WidgetMetrics? endMetrics =
        canAnimate ? _measureWidget(letterKeyRef) : null;

    setState(() {
      placedLetters[slotIndex] = '';
      placedLetterIds[slotIndex] = -1;
      _answerCorrect = false;
      _showResult = false;

      if (letterData != null) {
        letterData['placedInSlot'] = null;
        if (canAnimate) {
          letterData['isReturning'] = true;
        } else {
          letterData['isPlaced'] = false;
          letterData['isReturning'] = false;
        }
      }

      if (canAnimate) {
        _animatingSlots.add(slotIndex);
      } else {
        _animatingSlots.remove(slotIndex);
      }
    });

    if (canAnimate) {
      _startReturnAnimation(
        letter: letter,
        slotIndex: slotIndex,
        letterData: letterData!,
        startMetrics: startMetrics,
        endMetrics: endMetrics,
      );
    }
  }

  int _findFirstEmptySlot() {
    final List<int> sortedKeys = placedLetters.keys.toList()..sort();
    for (final index in sortedKeys) {
      if ((placedLetters[index] ?? '').isEmpty) {
        return index;
      }
    }
    return -1;
  }

  void _handleLetterTap(Map<String, dynamic> letterData) {
    if (letterData['isPlaced'] == true || _showResult) {
      return;
    }

    final int slotIndex = _findFirstEmptySlot();
    if (slotIndex == -1) {
      return;
    }

    final int letterId = letterData['id'] as int;
    final String letter = letterData['letter'] as String;
    final GlobalKey? letterKey = _letterKeys[letterId];
    final GlobalKey? slotKey = _slotKeys[slotIndex];
    final _WidgetMetrics? startMetrics = _measureWidget(letterKey);
    final _WidgetMetrics? endMetrics = _measureWidget(slotKey);

    _audio.playDropSound();

    setState(() {
      placedLetters[slotIndex] = letter;
      placedLetterIds[slotIndex] = letterId;
      letterData['isPlaced'] = true;
      letterData['placedInSlot'] = slotIndex;
      _animatingSlots.add(slotIndex);
    });

    _startFallAnimation(
      letter: letter,
      slotIndex: slotIndex,
      startMetrics: startMetrics,
      endMetrics: endMetrics,
    );
    _checkAnswer();
  }

  void _startFallAnimation({
    required String letter,
    required int slotIndex,
    _WidgetMetrics? startMetrics,
    _WidgetMetrics? endMetrics,
  }) {
    if (startMetrics == null || endMetrics == null) {
      if (_currentAnimatingSlot == slotIndex) {
        _currentAnimatingSlot = null;
      }
      _removeFallOverlay(
        slotIndex: slotIndex,
        forceReleaseLetter: _activeAnimation?.isReturn ?? false,
      );
      if (mounted) {
        setState(() {
          _animatingSlots.remove(slotIndex);
        });
      }
      return;
    }

    final OverlayState? overlayState = Overlay.of(context);
    if (overlayState == null) {
      if (_currentAnimatingSlot == slotIndex) {
        _currentAnimatingSlot = null;
      }
      _removeFallOverlay(
        slotIndex: slotIndex,
        forceReleaseLetter: _activeAnimation?.isReturn ?? false,
      );
      if (mounted) {
        setState(() {
          _animatingSlots.remove(slotIndex);
        });
      }
      return;
    }

    final int? previousSlot = _currentAnimatingSlot;
    if (previousSlot != null) {
      _removeFallOverlay(
        slotIndex: previousSlot,
        forceReleaseLetter: _activeAnimation?.isReturn ?? false,
      );
      if (mounted) {
        setState(() {
          _animatingSlots.remove(previousSlot);
        });
      }
    }

    final Offset adjustedEnd = Offset(
      endMetrics.offset.dx +
          (endMetrics.size.width - startMetrics.size.width) / 2,
      endMetrics.offset.dy +
          (endMetrics.size.height - startMetrics.size.height) / 2,
    );

    _fallAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );

    final Animation<Offset> positionAnimation = Tween<Offset>(
      begin: startMetrics.offset,
      end: adjustedEnd,
    ).animate(
      CurvedAnimation(
        parent: _fallAnimationController!,
        curve: Curves.easeOutCubic,
      ),
    );

    _fallOverlayEntry = OverlayEntry(
      builder: (context) {
        final Offset currentOffset = positionAnimation.value;
        return Positioned(
          left: currentOffset.dx,
          top: currentOffset.dy,
          child: SizedBox(
            width: startMetrics.size.width,
            height: startMetrics.size.height,
            child: _buildLetterContainer(
              letter,
              Colors.white,
              overrideSize: startMetrics.size,
            ),
          ),
        );
      },
    );

    overlayState.insert(_fallOverlayEntry!);

    _currentAnimatingSlot = slotIndex;
    _activeAnimation = _ActiveAnimation(
      slotIndex: slotIndex,
      letterData: null,
      isReturn: false,
    );

    _fallAnimationController!.addListener(() {
      _fallOverlayEntry?.markNeedsBuild();
    });

    _fallAnimationController!.addStatusListener((status) {
      if (status == AnimationStatus.completed ||
          status == AnimationStatus.dismissed) {
        _removeFallOverlay(slotIndex: slotIndex);
        if (_currentAnimatingSlot == slotIndex) {
          _currentAnimatingSlot = null;
        }
        if (mounted) {
          setState(() {
            _animatingSlots.remove(slotIndex);
          });
        }
      }
    });

    _fallAnimationController!.forward(from: 0);
  }

  void _startReturnAnimation({
    required String letter,
    required int slotIndex,
    required Map<String, dynamic> letterData,
    _WidgetMetrics? startMetrics,
    _WidgetMetrics? endMetrics,
  }) {
    letterData['isReturning'] = true;
    if (startMetrics == null || endMetrics == null) {
      if (mounted) {
        setState(() {
          letterData['isPlaced'] = false;
          letterData['isReturning'] = false;
          _animatingSlots.remove(slotIndex);
        });
      } else {
        letterData['isPlaced'] = false;
        letterData['isReturning'] = false;
      }
      if (_currentAnimatingSlot == slotIndex) {
        _currentAnimatingSlot = null;
      }
      _removeFallOverlay(slotIndex: slotIndex, forceReleaseLetter: true);
      return;
    }

    final OverlayState? overlayState = Overlay.of(context);
    if (overlayState == null) {
      if (mounted) {
        setState(() {
          letterData['isPlaced'] = false;
          letterData['isReturning'] = false;
          _animatingSlots.remove(slotIndex);
        });
      } else {
        letterData['isPlaced'] = false;
        letterData['isReturning'] = false;
      }
      if (_currentAnimatingSlot == slotIndex) {
        _currentAnimatingSlot = null;
      }
      _removeFallOverlay(slotIndex: slotIndex, forceReleaseLetter: true);
      return;
    }

    final int? previousSlot = _currentAnimatingSlot;
    if (previousSlot != null) {
      _removeFallOverlay(
        slotIndex: previousSlot,
        forceReleaseLetter: _activeAnimation?.isReturn ?? false,
      );
      if (mounted) {
        setState(() {
          _animatingSlots.remove(previousSlot);
        });
      }
    }

    _fallAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );

    final Offset adjustedEnd = Offset(
      endMetrics.offset.dx +
          (endMetrics.size.width - startMetrics.size.width) / 2,
      endMetrics.offset.dy +
          (endMetrics.size.height - startMetrics.size.height) / 2,
    );

    final Animation<Offset> positionAnimation = Tween<Offset>(
      begin: startMetrics.offset,
      end: adjustedEnd,
    ).animate(
      CurvedAnimation(
        parent: _fallAnimationController!,
        curve: Curves.easeOutCubic,
      ),
    );

    _fallOverlayEntry = OverlayEntry(
      builder: (context) {
        final Offset currentOffset = positionAnimation.value;
        return Positioned(
          left: currentOffset.dx,
          top: currentOffset.dy,
          child: SizedBox(
            width: startMetrics.size.width,
            height: startMetrics.size.height,
            child: _buildLetterContainer(
              letter,
              const Color(0xFF91D3FD),
              overrideSize: startMetrics.size,
            ),
          ),
        );
      },
    );

    overlayState.insert(_fallOverlayEntry!);

    _currentAnimatingSlot = slotIndex;
    _activeAnimation = _ActiveAnimation(
      slotIndex: slotIndex,
      letterData: letterData,
      isReturn: true,
    );

    _fallAnimationController!.addListener(() {
      _fallOverlayEntry?.markNeedsBuild();
    });

    _fallAnimationController!.addStatusListener((status) {
      if (status == AnimationStatus.completed ||
          status == AnimationStatus.dismissed) {
        _removeFallOverlay(slotIndex: slotIndex, forceReleaseLetter: true);
        if (_currentAnimatingSlot == slotIndex) {
          _currentAnimatingSlot = null;
        }
        if (mounted) {
          setState(() {
            letterData['isPlaced'] = false;
            letterData['isReturning'] = false;
            _animatingSlots.remove(slotIndex);
          });
        } else {
          letterData['isPlaced'] = false;
          letterData['isReturning'] = false;
        }
      }
    });

    _fallAnimationController!.forward(from: 0);
  }

  void _removeFallOverlay({int? slotIndex, bool forceReleaseLetter = false}) {
    _fallOverlayEntry?.remove();
    _fallOverlayEntry = null;
    final controllerToDispose = _fallAnimationController;
    _fallAnimationController = null;
    if (controllerToDispose != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        try {
          controllerToDispose.dispose();
        } catch (e) {
          debugPrint('Error disposing fall animation controller: $e');
        }
      });
    }
    if (_activeAnimation != null &&
        (slotIndex == null || slotIndex == _activeAnimation!.slotIndex)) {
      if (_activeAnimation!.isReturn) {
        final data = _activeAnimation!.letterData;
        if (data != null) {
          data['isReturning'] = false;
          if (forceReleaseLetter) {
            data['isPlaced'] = false;
          }
        }
      }
      _activeAnimation = null;
    }
    if (slotIndex != null && _currentAnimatingSlot == slotIndex) {
      _currentAnimatingSlot = null;
    }
    if (slotIndex == null) {
      _currentAnimatingSlot = null;
    }
  }

  void _handleNextQuestion() {
    if (_answerCorrect) {
      if (_isMixMode && widget.onComplete != null) {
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
      _createNewWord();

      _preloadNextBatch();
      _loadMoreItemsIfNeeded();
    } else {
      setState(() {
        for (var letterData in draggableLetters) {
          letterData['isPlaced'] = false;
          letterData['isReturning'] = false;
        }

        for (int i = 0; i < secretWordNoSpaces.length; i++) {
          placedLetters[i] = '';
          placedLetterIds[i] = -1;
        }

        _showResult = false;
        _answerCorrect = false;
        _animationKey = DateTime.now().millisecondsSinceEpoch.toString();
        _animatingSlots.clear();
      });
      _removeFallOverlay(forceReleaseLetter: true);
    }
  }

  @override
  void dispose() {
    if (!isMixMode) {
      SoundService.stop();
    }
    _audio.dispose();
    _flutterTts.stop();
    _removeFallOverlay(forceReleaseLetter: true);
    _streakService.resetSession();

    super.dispose();
  }

  Widget _buildDraggableLetter(
    Map<String, dynamic> letterData, {
    double? size,
  }) {
    final String letter = letterData['letter'];
    final bool isPlaced =
        (letterData['isPlaced'] ?? false) ||
        (letterData['isReturning'] ?? false);
    final scaler = ScreenScaler(context);
    final int letterId = letterData['id'] as int;
    final GlobalKey letterKey = _letterKeys.putIfAbsent(
      letterId,
      () => GlobalKey(),
    );

    final double resolvedSize = size ?? scaler.w(48);

    final Widget letterContent =
        isPlaced
            ? SizedBox(width: resolvedSize, height: resolvedSize)
            : Draggable<Map<String, dynamic>>(
              data: letterData,
              feedback: Transform.scale(
                scale: 1.15,
                child: Material(
                  color: Colors.transparent,
                  child: _buildLetterContainer(
                    letter,
                    Colors.transparent,
                    isJumbledLetter: false,
                    overrideSize: Size(resolvedSize, resolvedSize),
                  ),
                ),
              ),
              childWhenDragging: _buildLetterContainer(
                letter,
                const Color(0xFF1A8AE5).withOpacity(0.4),
                textColor: Colors.white.withOpacity(0.6),
                overrideSize: Size(resolvedSize, resolvedSize),
              ),
              child: _buildLetterContainer(
                letter,
                Colors.transparent,
                isJumbledLetter: true,
                overrideSize: Size(resolvedSize, resolvedSize),
              ),
            );

    return KeyedSubtree(
      key: letterKey,
      child: GestureDetector(
        onTap: isPlaced ? null : () => _handleLetterTap(letterData),
        child: letterContent,
      ),
    );
  }

  _LetterLayoutMetrics _resolveAnswerSlotLayout(double availableWidth) {
    final List<String> words = secretWord
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    final int maxWordLength = words.isEmpty
        ? 1
        : words.map((w) => w.length).reduce(max);

    final int letterCount = max(maxWordLength, 1);
    final double safeWidth = max(1.0, availableWidth - scaler.w(4));
    final double desiredSpacing =
        letterCount > 10
            ? scaler.s(5)
            : letterCount > 7
            ? scaler.s(6)
            : scaler.s(8);
    final double desiredSize =
        letterCount <= 5
            ? scaler.w(62)
            : letterCount <= 7
            ? scaler.w(54)
            : letterCount <= 10
            ? scaler.w(46)
            : scaler.w(40);
    final double fitSize =
        (safeWidth - desiredSpacing * (letterCount - 1)) / letterCount;
    final double itemSize = min(desiredSize, fitSize).clamp(1.0, scaler.w(66));

    return _LetterLayoutMetrics(itemSize: itemSize, spacing: desiredSpacing);
  }

  _LetterLayoutMetrics _resolvePromptLetterLayout(double availableWidth) {
    final int letterCount = max(secretWordNoSpaces.length, 1);
    final int rowCount = letterCount > 6 ? 2 : 1;
    final int maxPerRow = rowCount == 1 ? letterCount : 6;
    final double safeWidth = max(1.0, availableWidth - scaler.w(4));
    final double desiredSpacing =
        letterCount > 10
            ? scaler.s(7)
            : letterCount > 6
            ? scaler.s(8)
            : scaler.s(11);
    final double desiredSize =
        letterCount <= 5
            ? scaler.w(66)
            : letterCount <= 8
            ? scaler.w(58)
            : letterCount <= 11
            ? scaler.w(50)
            : scaler.w(44);
    final double fitSize =
        (safeWidth - desiredSpacing * (maxPerRow - 1)) / maxPerRow;
    final double itemSize = min(desiredSize, fitSize).clamp(1.0, scaler.w(70));

    return _LetterLayoutMetrics(itemSize: itemSize, spacing: desiredSpacing);
  }

  _WordLetterRows _buildPromptLetterRows() {
    if (draggableLetters.isEmpty) {
      return const _WordLetterRows(rows: <List<Map<String, dynamic>>>[]);
    }

    final List<Map<String, dynamic>> firstRow = draggableLetters
        .take(6)
        .toList(growable: false);
    final List<Map<String, dynamic>> secondRow = draggableLetters
        .skip(6)
        .toList(growable: false);

    return _WordLetterRows(
      rows: <List<Map<String, dynamic>>>[
        firstRow,
        if (secondRow.isNotEmpty) secondRow,
      ],
    );
  }

  Widget _buildPromptLetters({required double size, required double spacing}) {
    final _WordLetterRows letterRows = _buildPromptLetterRows();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (
          int rowIndex = 0;
          rowIndex < letterRows.rows.length;
          rowIndex++
        ) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 0; i < letterRows.rows[rowIndex].length; i++) ...[
                if (i > 0) SizedBox(width: spacing),
                _buildDraggableLetter(letterRows.rows[rowIndex][i], size: size),
              ],
            ],
          ),
          if (rowIndex < letterRows.rows.length - 1)
            SizedBox(height: spacing * 1.5),
        ],
      ],
    );
  }

  Widget _buildLetterContainer(
    String letter,
    Color color, {
    Size? overrideSize,
    Color? textColor,
    bool isJumbledLetter = false,
  }) {
    final double resolvedWidth = overrideSize?.width ?? scaler.w(48);
    final double resolvedHeight = overrideSize?.height ?? scaler.h(48);
    final double fontScale =
        overrideSize != null
            ? (overrideSize.width / scaler.w(48)).clamp(0.7, 1.4)
            : 1.0;
    final double resolvedFontSize =
        (isJumbledLetter ? scaler.f(24) : scaler.f(28)) * fontScale;

    if (isJumbledLetter) {
      // LOẠI DƯỚI (POOL): Chữ trắng, nền xanh, không shadow (hoặc shadow nhẹ)
      return Container(
        width: resolvedWidth,
        height: resolvedHeight,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFF2EABFB),
          borderRadius: BorderRadius.circular(scaler.r(12)),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0081D5),
              offset: Offset(0, scaler.h(5)),
              blurRadius: 0,
              spreadRadius: 0,
            ),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.all(scaler.s(4)),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              letter,
              style: TextStyle(
                color: const Color(0xFFFFEB3B),
                fontSize: resolvedFontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      );
    }

    // LOẠI TRÊN (EMPTY SLOT/PLACED): Chữ xanh, nền trắng, đổ bóng 3D
    return Container(
      width: resolvedWidth,
      height: resolvedHeight,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(scaler.r(12)),
        border: Border.all(
          color: const Color(0xFF2EABFB).withOpacity(0.5),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2EABFB),
            offset: Offset(0, scaler.h(3)),
            blurRadius: 0,
            spreadRadius: 0,
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(scaler.s(4)),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            letter,
            style: TextStyle(
              color: textColor ?? const Color(0xFF2EABFB),
              fontSize: resolvedFontSize,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSlotDragFeedback({
    required String letter,
    required double size,
    required bool isIncorrect,
  }) {
    return Material(
      color: Colors.transparent,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(scaler.r(12)),
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF2EABFB).withOpacity(0.2),
              offset: const Offset(0, 4),
              blurRadius: 8,
              spreadRadius: 0,
            ),
          ],
        ),
        child: Text(
          letter,
          style: TextStyle(
            fontSize: scaler.f((size / 48.0) * 28),
            fontWeight: FontWeight.w900,
            color: isIncorrect ? Colors.red : Colors.black87,
          ),
        ),
      ),
    );
  }

  Widget _buildSlotDragPlaceholder(double size) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(scaler.r(12)),
        color: Colors.white.withOpacity(0.6),
      ),
      child: CustomPaint(
        size: Size(size, size),
        painter: DashedRectPainter(
          color: const Color(0xFF2EABFB),
          strokeWidth: 1.5,
          dashWidth: 5.0,
          dashSpace: 3.5,
          radius: scaler.r(12),
        ),
      ),
    );
  }

  Widget _buildGameImage(String imagePath) {
    if (imagePath.startsWith('http://') || imagePath.startsWith('https://')) {
      return CachedNetworkImage(
        imageUrl: imagePath,
        fit: BoxFit.contain,
        placeholder: (context, url) {
          if (_preloadedImages.contains(url)) {
            return const SizedBox.shrink();
          }
          return const Center(child: CircularProgressIndicator());
        },
        errorWidget: (context, url, error) {
          return Image.asset(
            'assets/images/word-scramble/rabit.png',
            fit: BoxFit.contain,
          );
        },
      );
    } else {
      return Image.asset(
        imagePath.isNotEmpty
            ? imagePath
            : 'assets/images/word-scramble/rabit.png',
        fit: BoxFit.contain,
      );
    }
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
          ),
          SizedBox(height: scaler.h(20)),
          Text(
            'Loading games...',
            style: TextStyle(
              color: Colors.white,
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
            Icon(Icons.error_outline, size: scaler.s(64), color: Colors.white),
            SizedBox(height: scaler.h(20)),
            Text(
              _errorMessage ?? 'Failed to load games',
              style: TextStyle(
                color: Colors.white,
                fontSize: scaler.f(18),
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: scaler.h(20)),
            ElevatedButton(
              onPressed: _loadGameItems,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF87CEEB),
                padding: EdgeInsets.symmetric(
                  horizontal: scaler.w(32),
                  vertical: scaler.h(12),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(scaler.r(24)),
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
          ],
        ),
      ),
    );
  }

  Widget _buildEmptySlotsGrid({
    double? size,
    double? spacing,
    double? maxWidth,
  }) {
    if (secretWordNoSpaces.isEmpty) return const SizedBox.shrink();

    final double resolvedSize = size ?? scaler.w(42.0);
    final double resolvedSpacing = spacing ?? scaler.s(8.0);

    final List<String> words = secretWord
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();

    if (words.length <= 1) {
      return Align(
        alignment: Alignment.center,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth ?? double.infinity),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int index = 0; index < secretWordNoSpaces.length; index++) ...[
                if (index > 0) SizedBox(width: resolvedSpacing),
                _buildEmptySlot(index, resolvedSize),
              ],
            ],
          ),
        ),
      );
    } else {
      int currentGlobalIndex = 0;
      final List<Widget> wordRows = [];

      for (int i = 0; i < words.length; i++) {
        final String word = words[i];
        final int startIndex = currentGlobalIndex;
        final int endIndex = startIndex + word.length;
        currentGlobalIndex = endIndex;

        final Alignment alignment;
        if (words.length == 2) {
          alignment = i == 0 ? Alignment.centerLeft : Alignment.centerRight;
        } else {
          alignment = Alignment.center;
        }

        wordRows.add(
          Align(
            alignment: alignment,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (int index = startIndex; index < endIndex; index++) ...[
                  if (index > startIndex) SizedBox(width: resolvedSpacing),
                  _buildEmptySlot(index, resolvedSize),
                ],
              ],
            ),
          ),
        );

        if (i < words.length - 1) {
          wordRows.add(SizedBox(height: resolvedSpacing * 1.5));
        }
      }

      return Align(
        alignment: Alignment.center,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth ?? double.infinity),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: wordRows,
          ),
        ),
      );
    }
  }

  Widget _buildEmptySlot(int index, double size) {
    final bool hasLetter = placedLetters[index]?.isNotEmpty == true;
    final isIncorrectAnswer =
        _showResult &&
        !_answerCorrect &&
        hasLetter &&
        placedLetters[index] != secretWordNoSpaces[index];
    final bool isAnimating = _animatingSlots.contains(index);
    final bool showFilledState = hasLetter && !isAnimating;
    final GlobalKey slotKey = _slotKeys.putIfAbsent(index, () => GlobalKey());

    return KeyedSubtree(
      key: slotKey,
      child: DragTarget<Map<String, dynamic>>(
        onWillAccept: (data) {
          if (_showResult) return false;
          return true;
        },
        onAccept: (data) {
          _audio.playDropSound();

          final int? draggedFromSlot = data['placedInSlot'] as int?;
          final String? existingLetter = placedLetters[index];
          final int? existingLetterId = placedLetterIds[index];
          
          Map<String, dynamic>? existingLetterData;
          if (existingLetterId != null && existingLetterId >= 0) {
            existingLetterData = _getLetterDataById(existingLetterId);
          }
          if (existingLetterData == null && existingLetter != null && existingLetter.isNotEmpty) {
            for (final d in draggableLetters) {
              if (d['letter'] == existingLetter && d['isPlaced'] == true) {
                existingLetterData = d;
                break;
              }
            }
          }

          setState(() {
            if (existingLetter != null &&
                existingLetter.isNotEmpty &&
                existingLetterId != null) {
              if (draggedFromSlot != null && existingLetterData != null) {
                placedLetters[draggedFromSlot] = existingLetter;
                placedLetterIds[draggedFromSlot] = existingLetterId;
                existingLetterData['placedInSlot'] = draggedFromSlot;
              } else if (existingLetterData != null) {
                existingLetterData['isPlaced'] = false;
                existingLetterData['isReturning'] = false;
                existingLetterData['placedInSlot'] = null;
              }
            } else if (draggedFromSlot != null) {
              placedLetters[draggedFromSlot] = '';
              placedLetterIds[draggedFromSlot] = -1;
            }

            placedLetters[index] = data['letter'];
            placedLetterIds[index] = data['id'];
            data['isPlaced'] = true;
            data['isReturning'] = false;
            data['placedInSlot'] = index;
          });
          _checkAnswer();
        },
        builder: (context, candidateData, rejectedData) {
          final int? letterId = placedLetterIds[index];
          final String currentLetter = placedLetters[index] ?? '';
          Widget slotVisual;

          if (showFilledState) {
            slotVisual = _buildLetterContainer(
              currentLetter,
              Colors.white,
              overrideSize: Size(size, size),
              isJumbledLetter: false,
              textColor:
                  _showResult && _answerCorrect
                      ? const Color(0xFF12B76A)
                      : (isIncorrectAnswer
                          ? const Color(0xFFFF5C5D)
                          : const Color(0xFF2EABFB)),
            );
          } else {
            slotVisual = Container(
              width: size,
              height: size,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(scaler.r(12)),
                color:
                    candidateData.isNotEmpty
                        ? const Color(0xFF2EABFB).withOpacity(0.15)
                        : Colors.white.withOpacity(0.6),
              ),
              child: CustomPaint(
                size: Size(size, size),
                painter: DashedRectPainter(
                  color: const Color(0xFF2EABFB).withOpacity(0.5),
                  strokeWidth: 1.5,
                  dashWidth: 5.0,
                  dashSpace: 3.5,
                  radius: scaler.r(12),
                ),
              ),
            );
          }

          if (showFilledState && !_showResult && !isAnimating) {
            final Map<String, dynamic>? letterData = _getLetterDataById(
              letterId,
            );
            if (letterData != null) {
              if ((letterData['placedInSlot'] as int?) != index) {
                letterData['placedInSlot'] = index;
              }
              slotVisual = Draggable<Map<String, dynamic>>(
                data: letterData,
                feedback: _buildSlotDragFeedback(
                  letter: currentLetter,
                  size: size,
                  isIncorrect: isIncorrectAnswer,
                ),
                childWhenDragging: _buildSlotDragPlaceholder(size),
                onDragEnd: (details) {
                  if (!details.wasAccepted) {
                    _audio.playDropSound();
                    _returnLetterFromSlot(index);
                  }
                },
                child: slotVisual,
              );
            }
          }

          return GestureDetector(
            onTap: () {
              if (isAnimating) {
                return;
              }
              if (!_showResult &&
                  placedLetters[index] != null &&
                  placedLetters[index]!.isNotEmpty) {
                _audio.playDropSound();
                _returnLetterFromSlot(index);
              }
            },
            child: slotVisual,
          );
        },
      ),
    );
  }

  // Play sound effects and show result in main container
  void _checkAnswer() async {
    if (_showResult || secretWordNoSpaces.isEmpty) {
      return;
    }

    final currentAnswer = placedLetters.values.join();
    if (currentAnswer.length != secretWordNoSpaces.length) {
      return;
    }

    final isCorrect = currentAnswer == secretWordNoSpaces;

    // Check progress before recording answer to detect if milestone will be reached
    final progressBefore = !_isMixMode ? _streakService.progress : 0.0;
    final streakBefore = !_isMixMode ? _streakService.currentStreak : 0;

    // Nếu còn slot đang animating, chờ animation xong mới hiện kết quả
    if (_animatingSlots.isNotEmpty || _currentAnimatingSlot != null) {
      await Future.delayed(const Duration(milliseconds: 350));
    }

    _animatingSlots.clear();
    _currentAnimatingSlot = null;
    _removeFallOverlay();

    if (!mounted) return;

    setState(() {
      _answerCorrect = isCorrect;
      _showResult = true;
      _animationKey = DateTime.now().millisecondsSinceEpoch.toString();
    });

    if (isCorrect) {
      if (!_isMixMode) {
        _streakService.recordAnswer(isCorrect: isCorrect);
      }
      final progressAfter = !_isMixMode ? _streakService.progress : 0.0;
      final streakAfter = !_isMixMode ? _streakService.currentStreak : 0;
      final milestoneTriggered =
          isCorrect &&
          streakAfter > streakBefore &&
          _hasMilestoneCrossed(progressBefore, progressAfter);

      if (milestoneTriggered) {
        await Future.delayed(const Duration(milliseconds: 2200));
      }

      final hasAudio = _gameItems.isNotEmpty &&
          _currentGameIndex < _gameItems.length &&
          _gameItems[_currentGameIndex].audio != null &&
          _gameItems[_currentGameIndex].audio!.isNotEmpty;

      if (!hasAudio) {
        await _speakWord();
      }

      if (mounted) {
        setState(() {
          showCongratsOverlay = true;
        });
      }
    } else {
      _audio.playWrongSound();
      // Auto reset when incorrect after a delay
      await Future.delayed(const Duration(milliseconds: 2000));
      if (mounted && _showResult && !_answerCorrect) {
        _handleNextQuestion();
      }
    }
  }

  bool _hasMilestoneCrossed(double progressBefore, double progressAfter) {
    final milestones = [0.25, 0.50, 0.75, 1.0];
    for (final milestone in milestones) {
      if (progressBefore < milestone && progressAfter >= milestone) {
        return true;
      }
    }
    return false;
  }

  @override
  void didUpdateWidget(WordGameScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    handleVisibilityChange(oldWidget.isVisible, widget.isVisible);
  }

  @override
  Widget build(BuildContext context) {
    scaler = ScreenScaler(context);

    // Show flamingo overlay only on first load of the game
    // In mix mode, only show when widget is actually visible to user
    final shouldShowFlamingo =
        isMixMode
            ? (!hasShownFlamingo && isVisible)
            : (!hasShownFlamingo &&
                !_isLoadingGames &&
                _gameItems.isNotEmpty &&
                _currentGameIndex == 0);

    if (shouldShowFlamingo) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !hasShownFlamingo) {
          showFlamingoAnimation();
        }
      });
    }
    final child = CongratsOverlay(
      show: showCongratsOverlay,
      pronunciationAudioUrl: (_gameItems.isNotEmpty && _currentGameIndex < _gameItems.length)
          ? _gameItems[_currentGameIndex].audio
          : null,
      onAnimationComplete: () {
        setState(() {
          showCongratsOverlay = false;
        });
        if (mounted) {
          _handleNextQuestion();
        }
      },
      child: FlamingoOverlay(
        soundAssetPath: 'sounds/word-scramble.mp3',
        show: showFlamingo,
        onAnimationComplete: handleFlamingoAnimationComplete,
        child: Scaffold(
          backgroundColor: Colors.white,
          appBar:
              widget.hideAppBar
                  ? null
                  : AppBar(
                    centerTitle: true,
                    title: Text(
                      widget.title ?? context.l10n.word_scramble_title,
                      style: const TextStyle(
                        color: Color(0xFF2EABFB),
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    backgroundColor: Colors.white,
                    elevation: 0,
                    leading: Padding(
                      padding: EdgeInsets.only(left: scaler.w(16)),
                      child: CustomCloseButton(
                        onPressed: () {
                          SoundService.stop();
                          _preloadService.reset();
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
                      padding: scaler.pa(20),
                      child: Column(
                        children: [
                          Expanded(
                            child: Stack(
                              children: [
                                Container(
                                  width: double.infinity,
                                  margin: EdgeInsets.only(top: scaler.s(20)),
                                  clipBehavior: Clip.antiAliasWithSaveLayer,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(
                                      scaler.r(24),
                                    ),
                                    border: Border.all(
                                      color:
                                          _showResult
                                              ? (_answerCorrect
                                                  ? const Color(0xFF3DC485)
                                                  : const Color(0xFFFF5C5D))
                                              : const Color(0xFF91D3FD),
                                      width: scaler.w(4),
                                    ),
                                  ),
                                  child: Stack(
                                    children: [
                                      Positioned.fill(
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            scaler.r(20),
                                          ),
                                          child: Stack(
                                            children: [
                                              Positioned.fill(
                                                child: SvgPicture.asset(
                                                  'assets/images/word-scramble/bg_scramble_1.svg',
                                                  fit: BoxFit.cover,
                                                ),
                                              ),
                                              Positioned.fill(
                                                child: BackdropFilter(
                                                  filter: ImageFilter.blur(
                                                    sigmaX: 2.0,
                                                    sigmaY: 2.0,
                                                  ),
                                                  child: Container(
                                                    color: Colors.white
                                                        .withOpacity(0.1),
                                                  ),
                                                ),
                                              ),
                                              if (_showResult)
                                                Positioned.fill(
                                                  child: Container(
                                                    color:
                                                        _answerCorrect
                                                            ? const Color(
                                                              0xFFD7FFB9,
                                                            ).withOpacity(0.8)
                                                            : const Color(
                                                              0xFFFFF4F4,
                                                            ).withOpacity(0.8),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      Padding(
                                        padding: EdgeInsets.only(
                                          left: scaler.w(20),
                                          right: scaler.w(20),
                                          top: scaler.h(20),
                                          bottom: scaler.h(28),
                                        ),
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.start,
                                          children: [
                                            // 1. TOP SECTION: Image (Tăng kích thước)
                                            SizedBox(height: scaler.h(10)),
                                            Expanded(
                                              child: Container(
                                                constraints: BoxConstraints(
                                                  maxHeight: scaler.h(
                                                    320,
                                                  ), // Slightly more on tall screens
                                                  maxWidth: scaler.w(280),
                                                ),
                                                alignment: Alignment.center,
                                                child: _buildGameImage(
                                                  currentImagePath,
                                                ),
                                              ),
                                            ),

                                            SizedBox(
                                              height: scaler.h(10),
                                            ), // Small fixed buffer after image
                                            // 2. MIDDLE SECTION: Feedback or Pool
                                            if (_showResult) ...[
                                              Container(
                                                height: scaler.h(
                                                  64,
                                                ), // Fixed height for vertical consistency
                                                padding: EdgeInsets.symmetric(
                                                  horizontal: scaler.w(16),
                                                ),
                                                child: Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.center,
                                                  children: [
                                                    _answerCorrect
                                                        ? Container(
                                                          width: scaler.h(56),
                                                          height: scaler.h(56),
                                                          decoration:
                                                              const BoxDecoration(
                                                                color: Color(
                                                                  0xFFA3F368,
                                                                ),
                                                                shape:
                                                                    BoxShape
                                                                        .circle,
                                                              ),
                                                          child: Icon(
                                                            Icons.check,
                                                            color: const Color(
                                                              0xFF199219,
                                                            ),
                                                            size: scaler.h(36),
                                                          ),
                                                        )
                                                        : Icon(
                                                          Icons.cancel,
                                                          color: const Color(
                                                            0xFFFF5C5D,
                                                          ),
                                                          size: scaler.h(56),
                                                        ),
                                                    SizedBox(
                                                      width: scaler.w(12),
                                                    ),
                                                    Flexible(
                                                      child: Text(
                                                        _answerCorrect
                                                            ? context
                                                                .l10n
                                                                .correct
                                                            : context
                                                                .l10n
                                                                .incorrect,
                                                        style: TextStyle(
                                                          fontSize: scaler.f(
                                                            36,
                                                          ),
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          color:
                                                              _answerCorrect
                                                                  ? const Color(
                                                                    0xFF3DC485,
                                                                  )
                                                                  : const Color(
                                                                    0xFFFF5C5D,
                                                                  ),
                                                        ),
                                                        textAlign:
                                                            TextAlign.left,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              if (_answerCorrect &&
                                                  _gameItems.isNotEmpty &&
                                                  _currentGameIndex <
                                                      _gameItems.length &&
                                                  (_gameItems[_currentGameIndex]
                                                          .hint
                                                          ?.isNotEmpty ??
                                                      false))
                                                Padding(
                                                  padding: EdgeInsets.only(
                                                    top: scaler.h(8),
                                                    left: scaler.w(16),
                                                    right: scaler.w(16),
                                                  ),
                                                  child: Text(
                                                    _gameItems[_currentGameIndex]
                                                        .hint!,
                                                    style: TextStyle(
                                                      fontSize: scaler.f(14),
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      color: Colors.green[700],
                                                      fontStyle:
                                                          FontStyle.italic,
                                                    ),
                                                    textAlign: TextAlign.center,
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                            ] else ...[
                                              // PLAY: Draggable letters (Pool)
                                              showFlamingo &&
                                                      !flamingoAnimationComplete
                                                  ? const SizedBox.shrink()
                                                  : Container(
                                                    constraints: BoxConstraints(
                                                      maxHeight: scaler.h(158),
                                                    ),
                                                    padding:
                                                        EdgeInsets.symmetric(
                                                          horizontal: scaler.w(
                                                            0,
                                                          ),
                                                          vertical: scaler.h(
                                                            12,
                                                          ),
                                                        ),
                                                    alignment: Alignment.center,
                                                    child: LayoutBuilder(
                                                      builder: (
                                                        context,
                                                        constraints,
                                                      ) {
                                                        final layout =
                                                            _resolvePromptLetterLayout(
                                                              constraints
                                                                  .maxWidth,
                                                            );
                                                        return _buildPromptLetters(
                                                          size: layout.itemSize,
                                                          spacing:
                                                              layout.spacing,
                                                        );
                                                      },
                                                    ),
                                                  ),
                                            ],

                                            SizedBox(height: scaler.h(12)),

                                            // 3. BOTTOM SECTION: Slots or Correct Word
                                            if (!_answerCorrect) ...[
                                              // Normal or Incorrect state: Slots
                                              Container(
                                                constraints: BoxConstraints(
                                                  maxHeight: scaler.h(160),
                                                  minHeight: scaler.h(60),
                                                ),
                                                width: double.infinity,
                                                alignment: Alignment.center,
                                                child: LayoutBuilder(
                                                  builder: (
                                                    context,
                                                    constraints,
                                                  ) {
                                                    final layout =
                                                        _resolveAnswerSlotLayout(
                                                          constraints.maxWidth,
                                                        );
                                                    return _buildEmptySlotsGrid(
                                                      size: layout.itemSize,
                                                      spacing: layout.spacing,
                                                      maxWidth:
                                                          constraints.maxWidth,
                                                    );
                                                  },
                                                ),
                                              ),
                                            ] else ...[
                                              // Correct state: Word text
                                              Container(
                                                height: scaler.h(80),
                                                width: double.infinity,
                                                alignment: Alignment.center,
                                                padding: EdgeInsets.symmetric(
                                                  horizontal: scaler.w(20),
                                                ),
                                                child: FittedBox(
                                                  fit: BoxFit.scaleDown,
                                                  child: Text(
                                                    secretWord,
                                                    style: TextStyle(
                                                      fontSize: scaler.f(64),
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      color: const Color(
                                                        0xFF12B76A,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Positioned(
                                  top: 0,
                                  left: 0,
                                  right: 0,
                                  child: Center(
                                    child: Container(
                                      width: scaler.w(46.8),
                                      height: scaler.h(46.8),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withOpacity(
                                              0.15,
                                            ),
                                            offset: const Offset(0, 2),
                                            blurRadius: 6,
                                          ),
                                        ],
                                      ),
                                      child: IconButton(
                                        padding: EdgeInsets.zero,
                                        icon: SvgPicture.asset(
                                          'assets/images/volume-custom.svg',
                                          colorFilter: ColorFilter.mode(
                                            (showFlamingo &&
                                                    !flamingoAnimationComplete)
                                                ? Colors.grey
                                                : Colors.black,
                                            BlendMode.srcIn,
                                          ),
                                          height: scaler.h(22),
                                          width: scaler.h(22),
                                        ),
                                        onPressed:
                                            (showFlamingo &&
                                                    !flamingoAnimationComplete)
                                                ? null
                                                : _speakWord,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
          ),
        ),
      ),
    );

    return _isMixMode ? child : StreakCelebrationOverlay(child: child);
  }
}
