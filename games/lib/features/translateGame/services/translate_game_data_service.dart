import 'package:flutter/material.dart';
import 'package:mingo_games/features/translateGame/model/translateGame_model.dart';
import 'package:mingo_games/features/translateGame/repository/translateGame_repository.dart';
import 'package:mingo_games/features/translateGame/utils/translateGame_helper.dart';

/// Service for managing translate game data and optional audio preloading
///
/// Note: Previously named "ImagePreloadService" but translate game doesn't use images.
/// Translate game only uses text (sample, separate words, hint) and optional audio files.
/// This service handles:
/// - Loading and caching translate game items from API
/// - Randomizing items for gameplay
/// - Optional audio preloading (for future implementation)
class TranslateGameDataService {
  static final TranslateGameDataService _instance =
      TranslateGameDataService._internal();

  factory TranslateGameDataService() => _instance;
  TranslateGameDataService._internal();
  final TranslateGameRepository _repository = TranslateGameRepository();
  List<TranslateGameItem> _cachedItems = [];
  Set<String> _preloadedAudios = {};
  bool _hasPreloaded = false;
  int _currentPage = 0;
  static const int _itemsPerPage = 40;
  static const int _loadMoreThreshold = 10; // Load more when only 10 items left
  bool _isLoadingMore = false;
  bool _hasMoreData = true;
  List<TranslateGameItem> get cachedItems => _cachedItems;
  Set<String> get preloadedAudios => _preloadedAudios;
  bool get hasPreloaded => _hasPreloaded;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMoreData => _hasMoreData;
  int get remainingItems => _cachedItems.length;

  /// Check if specific audio is preloaded
  bool isAudioPreloaded(String audioUrl) {
    return _preloadedAudios.contains(audioUrl);
  }

  /// Check if should auto load more items
  bool shouldLoadMore() {
    return !_isLoadingMore &&
        _hasMoreData &&
        _cachedItems.length <= _loadMoreThreshold;
  }

  /// Get next item and automatically load more if needed
  TranslateGameItem? getNextItem(int index) {
    // Check if should auto load more
    if (shouldLoadMore()) {
      loadMoreItems();
    }

    // Return item if exists
    if (index < _cachedItems.length) {
      return _cachedItems[index];
    }
    return null;
  }

  /// Remove used items from cache (optional optimization)
  void removeUsedItems(int count) {
    if (count > 0 && count <= _cachedItems.length) {
      _cachedItems.removeRange(0, count);
      debugPrint(
        'Removed $count used items. Remaining: ${_cachedItems.length}',
      );

      // Auto load more if running low
      if (shouldLoadMore()) {
        loadMoreItems();
      }
    }
  }

  /// Reset service state
  void reset() {
    _cachedItems.clear();
    _preloadedAudios.clear();
    _hasPreloaded = false;
    _currentPage = 0;
    _isLoadingMore = false;
    _hasMoreData = true;
  }

  /// Load and randomize items with optional audio preloading
  Future<void> loadAndRandomizeItems({
    BuildContext? context,
    bool preloadAudios = false,
    int preloadCount = 10,
  }) async {
    try {
      // Reset loading states
      _isLoadingMore = false;
      _hasMoreData = true;

      debugPrint('Loading translate game items from API...');

      // Fetch items from API
      final items = await _repository.getTranslateGameItems(
        startRecord: 0,
        pageSize: _itemsPerPage,
      );

      // Filter valid items
      final validItems = TranslateGameHelper.filterValidItems(items);

      if (validItems.isNotEmpty) {
        // Randomize the items
        validItems.shuffle();
        _cachedItems = validItems;
        _currentPage = 1;
        _hasMoreData =
            validItems.length >=
            _itemsPerPage; // Check if there might be more data
        debugPrint('Loaded ${_cachedItems.length} translate game items');

        // Preload audios if context is provided and preloadAudios is true
        if (context != null && preloadAudios && _cachedItems.isNotEmpty) {
          await _preloadAudios(context, preloadCount);
        }

        _hasPreloaded = true;

        // Auto load more if we're already below threshold
        if (shouldLoadMore()) {
          loadMoreItems();
        }
      } else {
        debugPrint('No valid translate game items found');
        _cachedItems = [];
        _hasPreloaded = false;
        _hasMoreData = false;
      }
    } catch (e) {
      debugPrint('Error loading translate game items: $e');
      _cachedItems = [];
      _hasPreloaded = false;
      _hasMoreData = false;
    }
  }

  /// Load more items from API
  Future<void> loadMoreItems() async {
    if (_isLoadingMore || !_hasMoreData) return;

    try {
      _isLoadingMore = true;
      debugPrint('Loading more translate game items...');

      final newItems = await _repository.getTranslateGameItems(
        startRecord: _currentPage * _itemsPerPage,
        pageSize: _itemsPerPage,
      );

      final validNewItems = TranslateGameHelper.filterValidItems(newItems);

      if (validNewItems.isNotEmpty) {
        // Randomize new items and add to existing list
        validNewItems.shuffle();
        _cachedItems.addAll(validNewItems);
        _currentPage++;

        debugPrint(
          'Loaded ${validNewItems.length} more items. Total: ${_cachedItems.length}',
        );
      } else {
        debugPrint('No more valid items found');
        _hasMoreData = false;
      }
    } catch (e) {
      debugPrint('Error loading more translate game items: $e');
    } finally {
      _isLoadingMore = false;
    }
  }

  /// Preload audio files for smooth gameplay
  Future<void> _preloadAudios(BuildContext context, int count) async {
    final itemsToPreload = _cachedItems.take(count).toList();

    for (final item in itemsToPreload) {
      if (item.audio != null && item.audio!.isNotEmpty) {
        try {
          // Add the audio URL to preloaded set
          // Note: Audio preloading can be implemented here if needed
          // For now, we just track which audios should be preloaded
          _preloadedAudios.add(item.audio!);
          debugPrint('Marked audio for preloading: ${item.audio}');
        } catch (e) {
          debugPrint('Error preloading audio ${item.audio}: $e');
        }
      }
    }

    debugPrint('Marked ${_preloadedAudios.length} audio files for preloading');
  }
}
