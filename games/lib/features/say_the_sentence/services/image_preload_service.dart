import 'package:mingo_games/web/net_image.dart';
import 'package:flutter/material.dart';

import '../model/say_the_sentence_model.dart';
import '../repository/say_the_sentence_repository.dart';
import 'package:mingo_games/utils/preload_progress.dart';

class SayTheSentenceImagePreloadService {
  SayTheSentenceImagePreloadService._internal();
  static final SayTheSentenceImagePreloadService _instance =
      SayTheSentenceImagePreloadService._internal();
  factory SayTheSentenceImagePreloadService() => _instance;

  final SayTheSentenceRepository _repository = SayTheSentenceRepository();
  final Set<String> _preloadedImages = {};
  List<SayTheSentenceItem> _cachedItems = [];

  bool _isPreloading = false;
  bool _hasPreloaded = false;
  int _currentPage = 0;

  static const int _pageSize = 20;
  static const int _preloadItemCount = 20;

  bool get hasPreloaded => _hasPreloaded;
  List<SayTheSentenceItem> get cachedItems => List.unmodifiable(_cachedItems);
  Set<String> get preloadedImages => Set.unmodifiable(_preloadedImages);

  Future<void> preloadImages({
    required BuildContext context,
    PreloadProgressCallback? onProgress,
  }) async {
    if (_isPreloading || _hasPreloaded) return;

    _isPreloading = true;
    try {
      final response = await _repository.getSayTheSentenceItems(
        startRecord: 0,
        pageSize: _pageSize,
      );

      if (response.items.isEmpty) {
        _isPreloading = false;
        return;
      }

      _cachedItems = List<SayTheSentenceItem>.from(response.items);
      _currentPage = 1;

      final List<Future<void>> preloadTasks = [];
      final itemsToPreload = _cachedItems.take(_preloadItemCount);

      for (final item in itemsToPreload) {
        final sampleUrl = item.sample;
        if (sampleUrl != null &&
            sampleUrl.startsWith('http') &&
            !_preloadedImages.contains(sampleUrl)) {
          preloadTasks.add(
            precacheImage(
              CachedNetworkImageProvider(sampleUrl),
              context,
            ).then((_) {
              _preloadedImages.add(sampleUrl);
            }).catchError((_) {}),
          );
        }
      }

      await waitWithProgress(preloadTasks, onProgress: onProgress);
      _hasPreloaded = true;
    } catch (_) {
    } finally {
      _isPreloading = false;
    }
  }

  Future<void> loadMoreItems() async {
    if (_isPreloading) return;

    _isPreloading = true;
    try {
      final response = await _repository.getSayTheSentenceItems(
        startRecord: _currentPage * _pageSize,
        pageSize: _pageSize,
      );

      if (response.items.isEmpty) {
        _isPreloading = false;
        return;
      }

      _cachedItems.addAll(response.items);
      _currentPage++;
    } catch (_) {} finally {
      _isPreloading = false;
    }
  }

  void reset() {
    _preloadedImages.clear();
    _cachedItems.clear();
    _isPreloading = false;
    _hasPreloaded = false;
    _currentPage = 0;
  }

  bool isImagePreloaded(String url) => _preloadedImages.contains(url);
}
