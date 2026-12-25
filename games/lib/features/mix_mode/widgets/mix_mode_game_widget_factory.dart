import 'package:mingo_games/features/mix_mode/models/mix_mode_models.dart';
import 'package:mingo_games/features/mix_mode/models/mix_mode_score_result.dart';
import 'package:flutter/material.dart';

typedef MixModeWidgetBuilder =
    Widget Function(
      MixModeGameSegment segment,
      VoidCallback onComplete,
      ValueChanged<MixModeScoreResult>? onScoreResult,
      String segmentKey,
      bool isVisible,
    );

/// Factory to create game widgets based on gameId or gameCode using Registry pattern
class MixModeGameWidgetFactory {
  static final Map<String, MixModeWidgetBuilder> _registry =
      <String, MixModeWidgetBuilder>{};
  static bool _initialized = false;

  /// Initialize the registry. Now it stays empty by default and entries are
  /// added via [registerFeature] during app bootstrap.
  static void _initRegistry() {
    if (_initialized) return;
    _initialized = true;
  }

  /// Exposed method for external feature modules to register their own widgets.
  /// Standardizes registration by both ID and Code for maximum flexibility.
  static void registerFeature(
    List<dynamic> aliases,
    MixModeWidgetBuilder builder,
  ) {
    _initRegistry();
    for (final dynamic alias in aliases) {
      _registry[alias.toString().toLowerCase()] = builder;
    }
  }

  /// Whether a builder is registered for [alias] (a gameId or a gameCode).
  /// Container games (e.g. Spin the Wheel) use this to drop children they
  /// cannot host with game data + callbacks.
  static bool isRegistered(Object? alias) {
    _initRegistry();
    if (alias == null) return false;
    return _registry.containsKey(alias.toString().toLowerCase());
  }

  /// Creates a game widget by looking up the registry using gameId (preferred) or gameCode.
  static Widget? createGameWidget(
    MixModeGameSegment segment,
    VoidCallback onComplete, {
    ValueChanged<MixModeScoreResult>? onScoreResult,
    bool isVisible = true,
  }) {
    _initRegistry();

    // Priority 1: Check by Numeric gameId (converted to string)
    // Priority 2: Check by gameCode string
    final dynamic gameId = (segment.metadata['gameId'] ?? '').toString();
    final String keyByCode = segment.gameCode.toLowerCase();

    final String segmentKey =
        '${segment.gameCode}-${segment.id}-${segment.sequenceOrder}';

    // Try finding by ID first, then by Code
    MixModeWidgetBuilder? builder = _registry[gameId];
    if (builder != null) {
      debugPrint('[MixModeFactory] Match found for gameId: $gameId');
    } else {
      builder = _registry[keyByCode];
      if (builder != null) {
        debugPrint('[MixModeFactory] Match found for gameCode: $keyByCode');
      }
    }

    if (builder != null) {
      return builder(segment, onComplete, onScoreResult, segmentKey, isVisible);
    }

    debugPrint(
      '[MixModeFactory] No match found for gameId: $gameId or gameCode: $keyByCode',
    );

    return Scaffold(
      body: Center(
        child: Text(
          'Game not found: ${segment.gameCode} ($gameId)',
          style: const TextStyle(
            color: Colors.red,
            fontFamily: 'Outfit',
          ),
        ),
      ),
    );
  }
}
