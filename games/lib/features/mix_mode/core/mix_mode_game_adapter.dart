import 'package:flutter/foundation.dart';

typedef MixModeQuestionParser<T> = T? Function(Map<String, dynamic> content);

class MixModeGameAdapter<T> {
  const MixModeGameAdapter({required this.gameData, required this.parser});

  final Map<String, dynamic>? gameData;
  final MixModeQuestionParser<T> parser;

  bool get isMixMode => gameData != null;

  List<T> parseQuestions() {
    if (gameData == null) return <T>[];
    final List<Map<String, dynamic>> items =
        MixModePayloadExtractor.extractContentItems(gameData!);
    debugPrint(
      '[MixModeGameAdapter] Extracted ${items.length} content items from gameData',
    );
    final List<T> results = <T>[];
    for (final Map<String, dynamic> item in items) {
      try {
        final T? value = parser(item);
        if (value != null) {
          results.add(value);
        }
      } catch (error, stackTrace) {
        debugPrint(
          'MixModeGameAdapter parseQuestions error: $error\n$stackTrace',
        );
      }
    }
    debugPrint(
      '[MixModeGameAdapter] Successfully parsed ${results.length} questions',
    );
    return results;
  }
}

class MixModePayloadExtractor {
  static List<Map<String, dynamic>> extractContentItems(
    Map<String, dynamic> raw,
  ) {
    final Map<String, dynamic> normalized = Map<String, dynamic>.from(raw);
    final List<Map<String, dynamic>> items = <Map<String, dynamic>>[];

    void appendIfContent(Map<String, dynamic> candidate) {
      final dynamic content = candidate['content'];
      if (content is Map) {
        items.add(Map<String, dynamic>.from(content.cast<Object?, Object?>()));
      }
    }

    List<Map<String, dynamic>> extractList(dynamic source) {
      if (source is List) {
        return source
            .whereType<Map>()
            .map((dynamic e) => Map<String, dynamic>.from(e as Map))
            .toList();
      }
      return <Map<String, dynamic>>[];
    }

    items.addAll(extractList(normalized['listData']));

    if (items.isEmpty && normalized['data'] is Map<String, dynamic>) {
      final Map<String, dynamic> dataMap = Map<String, dynamic>.from(
        normalized['data'] as Map<String, dynamic>,
      );
      items.addAll(extractList(dataMap['listData']));
      if (items.isEmpty && dataMap['content'] is Map) {
        appendIfContent(dataMap);
      }
    }

    if (items.isEmpty && normalized['payload'] is Map<String, dynamic>) {
      final Map<String, dynamic> payload = Map<String, dynamic>.from(
        normalized['payload'] as Map<String, dynamic>,
      );
      items.addAll(extractList(payload['listData']));
      if (items.isEmpty && payload['content'] is Map) {
        appendIfContent(payload);
      }
    }

    if (items.isEmpty && normalized['content'] is Map) {
      appendIfContent(normalized);
    }

    if (items.isEmpty && normalized['data'] is List) {
      items.addAll(extractList(normalized['data']));
    }

    return items;
  }
}

class MixModeTextUtils {
  static String normalizePhonetic(String input) {
    String value = input.trim();
    if (value.isEmpty) return value;
    if (value.startsWith('/')) value = value.substring(1);
    if (value.endsWith('/')) value = value.substring(0, value.length - 1);
    return value;
  }
}
