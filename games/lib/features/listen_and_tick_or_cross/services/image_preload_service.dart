import 'package:mingo_games/web/net_image.dart';
import 'package:flutter/material.dart';

import '../model/listen_and_tick_or_cross_model.dart';
import '../repository/listen_and_tick_or_cross_repository.dart';
import 'package:mingo_games/utils/preload_progress.dart';

class ListenAndTickOrCrossImagePreloadService {
  ListenAndTickOrCrossImagePreloadService._internal();
  static final ListenAndTickOrCrossImagePreloadService _instance =
      ListenAndTickOrCrossImagePreloadService._internal();
  factory ListenAndTickOrCrossImagePreloadService() => _instance;

  final ListenAndTickOrCrossRepository _repository =
      ListenAndTickOrCrossRepository();
  final Set<String> _preloadedImages = {};
  List<ListenAndTickOrCrossItem> _cachedItems = [];

  bool _isPreloading = false;
  bool _hasPreloaded = false;
  int _currentPage = 0;

  static const int _pageSize = 20;

  bool get hasPreloaded => _hasPreloaded;
  List<ListenAndTickOrCrossItem> get cachedItems =>
      List.unmodifiable(_cachedItems);

  Future<void> preloadImages({
    required BuildContext context,
    PreloadProgressCallback? onProgress,
  }) async {
    if (_isPreloading || _hasPreloaded) return;

    _isPreloading = true;
    try {
      final response = await _repository.getItems(
        startRecord: 0,
        pageSize: _pageSize,
      );

      if (response.items.isEmpty) {
        _isPreloading = false;
        return;
      }

      _cachedItems = List<ListenAndTickOrCrossItem>.from(response.items);
      _currentPage = 1;

      final List<Future<void>> preloadTasks = [];
      for (final item in _cachedItems) {
        final imageUrl = item.sample;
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
      final response = await _repository.getItems(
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
}
