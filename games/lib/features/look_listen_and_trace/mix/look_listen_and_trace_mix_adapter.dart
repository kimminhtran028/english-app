import 'package:flutter/foundation.dart';
import 'package:mingo_games/features/look_listen_and_trace/model/look_listen_and_trace_item.dart';
import 'package:mingo_games/features/mix_mode/core/mix_mode_game_adapter.dart';

/// Adapter to parse game data from Mix Mode into LookListenAndTraceItem list
class LookListenAndTraceMixAdapter
    extends MixModeGameAdapter<List<LookListenAndTraceItem>> {
  LookListenAndTraceMixAdapter({required Map<String, dynamic>? gameData})
    : super(gameData: gameData, parser: _parseContent);

  static List<LookListenAndTraceItem>? _parseContent(
    Map<String, dynamic> content,
  ) {
    debugPrint(
      '[LookListenAndTraceMixAdapter] Parsing content: ${content.keys.toList()}',
    );

    final dynamic itemsData = content['items'];
    if (itemsData is! List) {
      debugPrint(
        '[LookListenAndTraceMixAdapter] No items array found in content',
      );
      return null;
    }

    final List<LookListenAndTraceItem> items = <LookListenAndTraceItem>[];

    for (final dynamic item in itemsData) {
      if (item is! Map) continue;
      try {
        final Map<String, dynamic> itemMap = Map<String, dynamic>.from(item);
        final LookListenAndTraceItem parsed = LookListenAndTraceItem.fromJson(
          itemMap,
        );
        if (parsed.isValid) {
          items.add(parsed);
          debugPrint(
            '[LookListenAndTraceMixAdapter] Parsed item: ${parsed.text}',
          );
        }
      } catch (e) {
        debugPrint('[LookListenAndTraceMixAdapter] Error parsing item: $e');
      }
    }

    return items.isNotEmpty ? items : null;
  }

  /// Flatten all content items into a single list
  List<LookListenAndTraceItem> parseItems() {
    if (gameData == null) return <LookListenAndTraceItem>[];

    final List<List<LookListenAndTraceItem>> allContentItems = parseQuestions();
    final List<LookListenAndTraceItem> flattened = <LookListenAndTraceItem>[];
    for (final contentItems in allContentItems) {
      flattened.addAll(contentItems);
    }

    debugPrint(
      '[LookListenAndTraceMixAdapter] Total items: ${flattened.length}',
    );
    return flattened;
  }
}
