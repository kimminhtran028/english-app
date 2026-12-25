import 'package:mingo_games/web/net_image.dart';
import 'package:flutter/material.dart';

import '../model/look_and_say_model.dart';
import '../repository/look_and_say_repository.dart';
import 'package:mingo_games/utils/preload_progress.dart';

class LookAndSayImagePreloadService {
  LookAndSayImagePreloadService._internal();
  static final LookAndSayImagePreloadService _instance =
      LookAndSayImagePreloadService._internal();
  factory LookAndSayImagePreloadService() => _instance;

  final LookAndSayRepository _repository = LookAndSayRepository();
  final Set<String> _preloadedImages = {};
  List<LookAndSayItem> _cachedItems = [];

  bool _isPreloading = false;
  bool _hasPreloaded = false;
  int _currentPage = 0;

  static const int _pageSize = 20;
  static const int _preloadItemCount = 20;

  bool get hasPreloaded => _hasPreloaded;
  List<LookAndSayItem> get cachedItems => List.unmodifiable(_cachedItems);
  Set<String> get preloadedImages => Set.unmodifiable(_preloadedImages);

  Future<void> preloadImages({
    required BuildContext context,
    PreloadProgressCallback? onProgress,
  }) async {
    if (_isPreloading || _hasPreloaded) return;

    _isPreloading = true;
    try {
      final response = await _repository.getLookAndSayItems(
        startRecord: 0,
        pageSize: _pageSize,
      );

      if (response.items.isEmpty) {
        _isPreloading = false;
        return;
      }

      _cachedItems = List<LookAndSayItem>.from(response.items);
      _currentPage = 1;

      final List<Future<void>> preloadTasks = [];
      final itemsToPreload = _cachedItems.take(_preloadItemCount);

      for (final item in itemsToPreload) {
        final sampleUrl = item.sample;
        if (sampleUrl != null &&
            sampleUrl.startsWith('http') &&
            !_preloadedImages.contains(sampleUrl)) {
          preloadTasks.add(
            precacheImage(CachedNetworkImageProvider(sampleUrl), context)
                .then((_) {
                  _preloadedImages.add(sampleUrl);
                })
                .catchError((_) {}),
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
      final response = await _repository.getLookAndSayItems(
        startRecord: _currentPage * _pageSize,
        pageSize: _pageSize,
      );

      if (response.items.isEmpty) {
        _isPreloading = false;
        return;
      }

      _cachedItems.addAll(response.items);
      _currentPage++;
    } catch (_) {
    } finally {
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
