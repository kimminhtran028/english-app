import 'package:mingo_games/web/net_image.dart';
import 'package:flutter/material.dart';

import '../model/read_and_match_model.dart';
import '../repository/read_and_match_repository.dart';
import 'package:mingo_games/utils/preload_progress.dart';

class ReadAndMatchImagePreloadService {
  ReadAndMatchImagePreloadService._internal();
  static final ReadAndMatchImagePreloadService _instance =
      ReadAndMatchImagePreloadService._internal();
  factory ReadAndMatchImagePreloadService() => _instance;

  final ReadAndMatchRepository _repository = ReadAndMatchRepository();
  final Set<String> _preloadedImages = {};
  List<ReadAndMatchItem> _cachedItems = [];

  bool _isPreloading = false;
  bool _hasPreloaded = false;
  int _currentPage = 0;

  static const int _pageSize = 20;

  bool get hasPreloaded => _hasPreloaded;
  List<ReadAndMatchItem> get cachedItems => List.unmodifiable(_cachedItems);

  Future<void> preloadImages({
    required BuildContext context,
    PreloadProgressCallback? onProgress,
  }) async {
    if (_isPreloading || _hasPreloaded) return;

    _isPreloading = true;
    try {
      final response = await _repository.getReadAndMatchItems(
        startRecord: 0,
        pageSize: _pageSize,
      );

      if (response.items.isEmpty) {
        _isPreloading = false;
        return;
      }

      _cachedItems = List<ReadAndMatchItem>.from(response.items);
      _currentPage = 1;

      final List<Future<void>> preloadTasks = [];
      for (final item in _cachedItems) {
        for (final pair in item.pairs) {
          final imageUrl = pair.imagePath;
          if (imageUrl.startsWith('http') &&
              !_preloadedImages.contains(imageUrl)) {
            preloadTasks.add(
              precacheImage(
                CachedNetworkImageProvider(imageUrl),
                context,
              ).then((_) {
                _preloadedImages.add(imageUrl);
              }).catchError((_) {}),
            );
          }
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
      final response = await _repository.getReadAndMatchItems(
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
}
