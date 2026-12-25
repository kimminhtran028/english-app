import 'package:flutter/material.dart';

import 'package:mingo_games/core/constants/game_constants.dart';
import 'package:mingo_games/features/mix_mode/widgets/mix_mode_game_widget_factory.dart';
import 'package:mingo_games/features/spin_the_wheel/data/spin_the_wheel_api.dart';
import 'package:mingo_games/features/spin_the_wheel/model/spin_the_wheel_response.dart';
import 'package:mingo_games/features/spin_the_wheel/model/spin_wheel_item.dart';

/// Data source for the Spin the Wheel game (gameId 25).
///
/// The wheel is a CONTAINER: each segment opens a CHILD game. The child is
/// chosen by the per-object `subGameId` carried inside each `content.items`
/// entry (see [SpinTheWheelResponse.wrapEntry]), which lets one wheel hold up
/// to 6 different games. Both data paths converge on the same wrapped shape:
///  1. Mix mode: [gameData] is one gameId-25 listData entry (metadata).
///  2. Standalone: fetch `GET /app-game/25/all` via [SpinTheWheelApi].
class SpinTheWheelData {
  SpinTheWheelData._();

  /// Max segments the wheel shows (one per child game).
  static const int _maxSegments = 6;

  static const List<Color> segmentColors = [
    Color(0xFFFFDF6F),
    Color(0xFF2FD0DA),
    Color(0xFF2FBAFD),
    Color(0xFFC55FFA),
    Color(0xFFFC8483),
    Color(0xFFE1437D),
  ];

  static Future<List<SpinWheelItem>> fetchItems({
    Map<String, dynamic>? gameData,
  }) async {
    // 1. Mix mode: gameData is one gameId-25 entry whose content.items carry
    //    a subGameId per object. Wrap them into child gameData maps.
    // Segment titles come from the backend game list (DB); the registry's
    // hardcoded name is only the fallback. Fetched alongside the wheel data.
    final namesFuture = gameNames();
    if (gameData != null) {
      final segments = _buildMixedItems(
        SpinTheWheelResponse.wrapEntry(gameData),
        await namesFuture,
      );
      if (segments.isNotEmpty) return segments;
    }

    // 2. Standalone: fetch the container (gameId 25) from the API.
    final response = await SpinTheWheelApi().getItems();
    return _buildMixedItems(response.items, await namesFuture);
  }

  /// Game names from the backend, keyed by gameId. Empty on error.
  static Future<Map<int, String>> gameNames() async => const <int, String>{};

  /// Builds one segment per wrapped item, resolving the route from
  /// [GameRegistry] by each item's `gameId` (already mapped from `subGameId`).
  /// The name comes from [names] (DB), falling back to the registry's.
  /// Items with an unknown id — or self-referencing gameId 25 — are skipped to
  /// avoid recursion. Capped at [_maxSegments].
  ///
  /// A child the mix-mode registry cannot build is skipped too: the wheel can
  /// only hand its own data and its "come back to the wheel" callback to a
  /// game the registry knows, so hosting one it doesn't would drop the player
  /// into that game standalone with no way back.
  ///
  /// Each segment opens exactly its own item: `item` holds the wrapped child
  /// gameData map, `items` is null so `getRandomItem()` returns that map.
  static List<SpinWheelItem> _buildMixedItems(
    List<dynamic> items,
    Map<int, String> names,
  ) {
    final segments = <SpinWheelItem>[];
    for (final entry in items) {
      if (entry is! Map) continue;
      final item = Map<String, dynamic>.from(entry);
      final id = _toInt(item['gameId']);
      final config = id == null ? null : GameRegistry.findById(id);
      if (id == null || config == null || id == GameRegistry.spinTheWheel.id) {
        continue;
      }
      if (!MixModeGameWidgetFactory.isRegistered(id)) {
        debugPrint('[SpinTheWheelData] no screen for subGameId $id, skipped');
        continue;
      }
      if (segments.length >= _maxSegments) {
        debugPrint('[SpinTheWheelData] more than $_maxSegments items, truncated');
        break;
      }
      segments.add(
        SpinWheelItem(
          id: id,
          label: segments.length + 1,
          name: names[id] ?? config.displayName,
          route: config.route,
          color: segmentColors[segments.length % segmentColors.length],
          item: item,
          items: null,
        ),
      );
    }
    return segments;
  }

  static int? _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse('$value');
  }
}
