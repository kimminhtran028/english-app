import 'dart:math' as math;
import 'dart:ui';

/// One segment on the wheel: a speak game the player can land on.
class SpinWheelItem {
  const SpinWheelItem({
    required this.id,
    required this.label,
    required this.name,
    required this.route,
    required this.color,
    this.item,
    this.items,
  });

  /// Backend game id (matches GameRegistry ids). Not unique on the wheel:
  /// multiple segments of the same game display different items.
  final int id;

  /// Number shown inside the segment badge (stays stable after removals).
  final int label;

  /// Display name, also passed as the game's title when navigating.
  final String name;

  /// Named route of the speak game.
  final String route;

  /// Segment color on the wheel.
  final Color color;

  /// The item this segment displays: one game item wrapped with the wheel's
  /// ids and its `content`. Passed as `gameData` to the opened screen; null
  /// lets the screen fetch its own data.
  final Map<String, dynamic>? item;

  /// All available items for this game. Used to pick a random item when the
  /// wheel lands on this segment.
  final List<Map<String, dynamic>>? items;

  /// Returns a random item from [items], or [item] if [items] is not available.
  Map<String, dynamic>? getRandomItem() {
    if (items == null || items!.isEmpty) {
      return item;
    }
    final random = math.Random();
    return items![random.nextInt(items!.length)];
  }
}
