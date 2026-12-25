import 'package:mingo_games/web/net_image.dart';
import 'package:flutter/material.dart';

import '../model/lets_count_model.dart';
import '../repository/lets_count_repository.dart';
import 'package:mingo_games/utils/preload_progress.dart';

class LetsCountImagePreloadService {
  LetsCountImagePreloadService._internal();
  static final LetsCountImagePreloadService _instance =
      LetsCountImagePreloadService._internal();
  factory LetsCountImagePreloadService() => _instance;

  final LetsCountRepository _repository = LetsCountRepository();
  final Set<String> _preloadedImages = {};
  List<CountQuestion> _cachedQuestions = [];

  bool _isPreloading = false;
  bool _hasPreloaded = false;
  int _currentPage = 0;

  static const int _pageSize = 20;
  static const int _preloadQuestionCount = 20;

  bool get hasPreloaded => _hasPreloaded;
  List<CountQuestion> get cachedQuestions => List.unmodifiable(_cachedQuestions);
  Set<String> get preloadedImages => Set.unmodifiable(_preloadedImages);

  Future<void> preloadImages({
    required BuildContext context,
    PreloadProgressCallback? onProgress,
  }) async {
    if (_isPreloading || _hasPreloaded) return;

    _isPreloading = true;
    try {
      final questions = await _repository.fetchQuestions(
        startRecord: 0,
        pageSize: _pageSize,
      );

      if (questions.isEmpty) {
        _isPreloading = false;
        return;
      }

      _cachedQuestions = List<CountQuestion>.from(questions);
      _currentPage = 1;

      final List<Future<void>> preloadTasks = [];
      final questionsToPreload = _cachedQuestions.take(_preloadQuestionCount);

      for (final question in questionsToPreload) {
        final imagePath = question.questionImagePath;
        if (imagePath.startsWith('http') && !_preloadedImages.contains(imagePath)) {
          preloadTasks.add(
            precacheImage(
              CachedNetworkImageProvider(imagePath),
              context,
            ).then((_) {
              _preloadedImages.add(imagePath);
            }).catchError((_) {
              // Ignore individual preload errors
            }),
          );
        }
      }

      await waitWithProgress(preloadTasks, onProgress: onProgress);
      _hasPreloaded = true;
    } catch (_) {
      // Ignore preload errors; the game can still fetch on demand.
    } finally {
      _isPreloading = false;
    }
  }

  Future<void> loadMoreQuestions() async {
    if (_isPreloading) return;

    _isPreloading = true;
    try {
      final questions = await _repository.fetchQuestions(
        startRecord: _currentPage * _pageSize,
        pageSize: _pageSize,
      );

      if (questions.isEmpty) {
        _isPreloading = false;
        return;
      }

      _cachedQuestions.addAll(questions);
      _currentPage++;
    } catch (_) {
      // Ignore load more errors for preload cache.
    } finally {
      _isPreloading = false;
    }
  }

  void reset() {
    _preloadedImages.clear();
    _cachedQuestions.clear();
    _isPreloading = false;
    _hasPreloaded = false;
    _currentPage = 0;
  }

  bool isImagePreloaded(String url) {
    return _preloadedImages.contains(url);
  }
}


