import 'package:mingo_games/web/net_image.dart';
import 'package:flutter/material.dart';

import '../model/listen_the_sentence_and_tick_the_correct_picture_model.dart';
import '../repository/listen_the_sentence_and_tick_the_correct_picture_repository.dart';
import 'package:mingo_games/utils/preload_progress.dart';

class ListenTheSentenceAndTickTheCorrectPictureImagePreloadService {
  ListenTheSentenceAndTickTheCorrectPictureImagePreloadService._internal();
  static final ListenTheSentenceAndTickTheCorrectPictureImagePreloadService
      _instance =
      ListenTheSentenceAndTickTheCorrectPictureImagePreloadService._internal();
  factory ListenTheSentenceAndTickTheCorrectPictureImagePreloadService() =>
      _instance;

  final ListenTheSentenceAndTickTheCorrectPictureRepository _repository =
      ListenTheSentenceAndTickTheCorrectPictureRepository();

  final Set<String> _preloadedImages = {};
  List<ListenTheSentenceAndTickTheCorrectPictureItem> _cachedItems = [];

  bool _isPreloading = false;
  bool _hasPreloaded = false;
  int _currentPage = 0;

  static const int _pageSize = 20;
  static const int _preloadItemCount = 20;

  bool get hasPreloaded => _hasPreloaded;
  List<ListenTheSentenceAndTickTheCorrectPictureItem> get cachedItems =>
      List.unmodifiable(_cachedItems);
  Set<String> get preloadedImages => Set.unmodifiable(_preloadedImages);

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

      _cachedItems =
          List<ListenTheSentenceAndTickTheCorrectPictureItem>.from(
              response.items);
      _currentPage = 1;

      final List<Future<void>> preloadTasks = [];
      final itemsToPreload = _cachedItems.take(_preloadItemCount);

      for (final item in itemsToPreload) {
        for (final pic in item.options) {
          if (pic.startsWith('http') && !_preloadedImages.contains(pic)) {
            preloadTasks.add(
              precacheImage(
                CachedNetworkImageProvider(pic),
                context,
              ).then((_) {
                _preloadedImages.add(pic);
              }).catchError((_) {}),
            );
          }
        }
      }

      await waitWithProgress(preloadTasks, onProgress: onProgress);
      _hasPreloaded = true;
    } catch (_) {
      // Game can still fetch on demand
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

  bool isImagePreloaded(String url) => _preloadedImages.contains(url);
}
