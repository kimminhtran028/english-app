import 'package:flutter/material.dart';
import 'package:mingo_games/web/net_image.dart';
import 'package:mingo_games/features/wordgame/repository/wordgame_repository.dart';
import 'package:mingo_games/features/wordgame/utils/wordgame_helper.dart';
import 'package:mingo_games/features/wordgame/model/wordgame_model.dart';
import 'package:mingo_games/utils/preload_progress.dart';

/// Service to preload WordGame images in background
/// Call this from Home Screen when displaying game cards
/// Items are randomized here and cached for use in WordGameScreen
class WordGameImagePreloadService {
  static final WordGameImagePreloadService _instance =
      WordGameImagePreloadService._internal();
  factory WordGameImagePreloadService() => _instance;
  WordGameImagePreloadService._internal();

  final WordgameRepository _repository = WordgameRepository();
  final Set<String> _preloadedImages = {};
  List<WordGameItem> _cachedItems = []; // Cache randomized items
  bool _isPreloading = false;
  bool _hasPreloaded = false;
  int _currentPage = 0;
  static const int _pageSize = 40;

  /// Check if images have been preloaded
  bool get hasPreloaded => _hasPreloaded;

  /// Get cached randomized items (for WordGameScreen to use)
  List<WordGameItem> get cachedItems => List.unmodifiable(_cachedItems);

  /// Get set of preloaded image URLs
  Set<String> get preloadedImages => Set.unmodifiable(_preloadedImages);

  /// Preload first N images in background
  /// Call this when Home Screen is displayed
  /// Items are fetched, randomized, and first N images are preloaded
  Future<void> preloadImages({
    required BuildContext context,
    int count = 10,
    PreloadProgressCallback? onProgress,
  }) async {
    // Don't preload if already done or in progress
    if (_isPreloading || _hasPreloaded) {
      debugPrint('WordGame images already preloaded or preloading');
      return;
    }

    _isPreloading = true;
    debugPrint('Starting WordGame image preload...');

    try {
      // Fetch game items from API (first page)
      final items = await _repository.getWordGameItems(
        startRecord: 0,
        pageSize: _pageSize,
      );

      // Filter valid items with images
      final validItems = WordGameHelper.filterValidItems(items);

      if (validItems.isEmpty) {
        debugPrint('No valid WordGame items to preload');
        _isPreloading = false;
        return;
      }

      // Randomize items and cache them
      _cachedItems = List.from(validItems)..shuffle();
      _currentPage = 1;

      debugPrint(
        'Fetched ${_cachedItems.length} items, randomized, preloading first $count images...',
      );

      // Preload first N images (parallel loading)
      final itemsToPreload = _cachedItems.take(count).toList();

      // Create list of futures for parallel loading
      final preloadFutures =
          itemsToPreload
              .where((item) => item.sample != null && item.sample!.isNotEmpty)
              .map((item) async {
                try {
                  await precacheImage(
                    CachedNetworkImageProvider(item.sample!),
                    context,
                  );
                  _preloadedImages.add(item.sample!);
                  debugPrint('Preloaded: ${item.sample}');
                  return true;
                } catch (e) {
                  debugPrint('Failed to preload image ${item.sample}: $e');
                  return false;
                }
              })
              .toList();

      // Wait for all images to load in parallel, reporting progress as each
      // settles. The futures already resolve internally (each entry catches
      // its own error and returns a bool), so re-awaiting them via
      // Future.wait below to collect results is safe and does not re-run
      // any work.
      await waitWithProgress(preloadFutures, onProgress: onProgress);
      final results = await Future.wait(preloadFutures);
      final successCount = results.where((success) => success).length;

      _hasPreloaded = true;
      debugPrint(
        'WordGame preload complete: $successCount/${itemsToPreload.length} images, ${_cachedItems.length} items cached',
      );
    } catch (e) {
      debugPrint('Error preloading WordGame images: $e');
    } finally {
      _isPreloading = false;
    }
  }

  /// Load more items from API and append to cached items
  /// Call this when player is near the end of current items
  Future<void> loadMoreItems() async {
    if (_isPreloading) {
      debugPrint('Already loading items, skipping...');
      return;
    }

    _isPreloading = true;
    debugPrint('Loading more WordGame items (page $_currentPage)...');

    try {
      final items = await _repository.getWordGameItems(
        startRecord: _currentPage * _pageSize,
        pageSize: _pageSize,
      );

      final validItems = WordGameHelper.filterValidItems(items);

      if (validItems.isEmpty) {
        debugPrint('No more valid items to load');
        _isPreloading = false;
        return;
      }

      // Randomize new items and append
      final newItems = List<WordGameItem>.from(validItems)..shuffle();
      _cachedItems.addAll(newItems);
      _currentPage++;

      debugPrint(
        'Loaded ${newItems.length} more items, total: ${_cachedItems.length}',
      );
    } catch (e) {
      debugPrint('Error loading more items: $e');
    } finally {
      _isPreloading = false;
    }
  }

  /// Reset preload state (for testing or refresh)
  void reset() {
    _preloadedImages.clear();
    _cachedItems.clear();
    _isPreloading = false;
    _hasPreloaded = false;
    _currentPage = 0;
    debugPrint('WordGame preload service reset');
  }

  /// Check if specific image is preloaded
  bool isImagePreloaded(String url) {
    return _preloadedImages.contains(url);
  }
}
