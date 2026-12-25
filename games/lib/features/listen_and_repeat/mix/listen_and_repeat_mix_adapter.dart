import 'package:flutter/foundation.dart';
import 'package:mingo_games/features/listen_and_repeat/model/listen_and_repeat_item.dart';
import 'package:mingo_games/features/mix_mode/core/mix_mode_game_adapter.dart';

/// Adapter to parse game data from Mix Mode into ListenAndRepeatItem list
class ListenAndRepeatMixAdapter
    extends MixModeGameAdapter<List<ListenAndRepeatItem>> {
  ListenAndRepeatMixAdapter({required Map<String, dynamic>? gameData})
    : super(gameData: gameData, parser: _parseContent);

  /// Parse a single content object which contains an 'items' array
  static List<ListenAndRepeatItem>? _parseContent(
    Map<String, dynamic> content,
  ) {
    debugPrint(
      '[ListenAndRepeatMixAdapter] Parsing content: ${content.keys.toList()}',
    );

    // Extract items array from content
    final dynamic itemsData = content['items'];
    if (itemsData is! List) {
      debugPrint('[ListenAndRepeatMixAdapter] No items array found in content');
      return null;
    }

    final List<ListenAndRepeatItem> items = <ListenAndRepeatItem>[];

    for (final dynamic item in itemsData) {
      if (item is! Map) continue;

      try {
        final Map<String, dynamic> itemMap = Map<String, dynamic>.from(item);
        final ListenAndRepeatItem parsed = ListenAndRepeatItem.fromJson(
          itemMap,
        );

        if (parsed.isValid) {
          items.add(parsed);
          debugPrint('[ListenAndRepeatMixAdapter] Parsed item: ${parsed.text}');
        } else {
          debugPrint(
            '[ListenAndRepeatMixAdapter] Invalid item (missing required fields): $itemMap',
          );
        }
      } catch (e) {
        debugPrint('[ListenAndRepeatMixAdapter] Error parsing item: $e');
      }
    }

    debugPrint(
      '[ListenAndRepeatMixAdapter] Parsed ${items.length} items from content',
    );
    return items.isNotEmpty ? items : null;
  }

  /// Parse all items from all content objects
  /// This flattens the nested structure: content[] -> items[]
  List<ListenAndRepeatItem> parseItems() {
    if (gameData == null) return <ListenAndRepeatItem>[];

    debugPrint(
      '[ListenAndRepeatMixAdapter] ========== PARSING GAME DATA ==========',
    );
    debugPrint(
      '[ListenAndRepeatMixAdapter] gameData keys: ${gameData!.keys.toList()}',
    );

    // Use base class to extract content items
    final List<List<ListenAndRepeatItem>> allContentItems = parseQuestions();

    // Flatten the list of lists into a single list
    final List<ListenAndRepeatItem> flattenedItems = <ListenAndRepeatItem>[];
    for (final List<ListenAndRepeatItem> contentItems in allContentItems) {
      flattenedItems.addAll(contentItems);
    }

    debugPrint(
      '[ListenAndRepeatMixAdapter] Total items parsed: ${flattenedItems.length}',
    );
    debugPrint(
      '[ListenAndRepeatMixAdapter] ==========================================',
    );

    return flattenedItems;
  }
}
