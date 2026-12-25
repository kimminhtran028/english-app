class LookAndSayItem {
  final int gameItemId;
  final int gameId;
  final int? gameLessonId;
  final String? name;
  final Map<String, dynamic> content;

  LookAndSayItem({
    required this.gameItemId,
    required this.gameId,
    this.gameLessonId,
    this.name,
    required this.content,
  });

  factory LookAndSayItem.fromJson(Map<String, dynamic> json) {
    return LookAndSayItem(
      gameItemId: json['gameItemId'] ?? 0,
      gameId: json['gameId'] ?? 0,
      gameLessonId: json['gameLessonId'],
      name: json['name'],
      content: json['content'] ?? {},
    );
  }

  /// The question text (e.g. "What is this?").
  String get question => content['question']?.toString() ?? '';

  /// Audio URL for the question.
  String? get questionAudio => content['questionAudio']?.toString();

  /// The full expected sentence the user must say.
  String get sentence => content['sentence']?.toString() ?? '';

  /// Keywords to highlight in the sentence display.
  List<String> get keywords {
    final list = content['keywords'] as List<dynamic>?;
    if (list == null) return [];
    return list
        .map((e) {
          if (e is Map) {
            return e['text']?.toString() ?? '';
          }
          return e.toString().trim();
        })
        .where((s) => s.isNotEmpty)
        .toList();
  }

  /// Keywords with detailed data (including color)
  List<KeywordData> get keywordData {
    final list = content['keywords'] as List<dynamic>?;
    if (list == null) return [];
    return list
        .map((e) {
          if (e is Map) {
            return KeywordData(
              text: e['text']?.toString() ?? '',
              color: e['color']?.toString(),
            );
          }
          return KeywordData(text: e.toString().trim());
        })
        .where((k) => k.text.isNotEmpty)
        .toList();
  }

  /// List of acceptable answers.
  List<String> get answers {
    final list = content['answers'] as List<dynamic>?;
    if (list == null) return [];
    return list
        .map((e) => e.toString().trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  /// Image URL.
  String? get sample => content['sample']?.toString();

  /// Audio URL for the correct answer.
  String? get audio => content['audio']?.toString();
}

class KeywordData {
  final String text;
  final String? color;

  KeywordData({required this.text, this.color});
}

class LookAndSayResponse {
  final int pageIndex;
  final int pageSize;
  final int total;
  final List<LookAndSayItem> items;

  LookAndSayResponse({
    required this.pageIndex,
    required this.pageSize,
    required this.total,
    required this.items,
  });

  factory LookAndSayResponse.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>?;
    final listData = data?['listData'] as List<dynamic>? ?? [];

    final List<LookAndSayItem> items = [];

    for (var element in listData) {
      if (element is Map<String, dynamic>) {
        final content = element['content'] as Map<String, dynamic>?;
        final subItems = content?['items'] as List<dynamic>?;

        if (subItems != null) {
          // New structure: content has a list of items
          for (var subItem in subItems) {
            if (subItem is Map<String, dynamic>) {
              final text = subItem['text']?.toString() ?? '';

              final newContent = {
                'sentence': text,
                'sample': subItem['image'],
                'audio': subItem['audio'],
                'answers': [text],
                'keywords': [text],
                'question': 'What is this?',
              };

              items.add(
                LookAndSayItem(
                  gameItemId: element['gameItemId'] ?? 0,
                  gameId: element['gameId'] ?? 0,
                  gameLessonId: element['gameLessonId'],
                  name: element['name'],
                  content: newContent,
                ),
              );
            }
          }
        } else {
          // Fallback to standard parsing if 'items' is not present
          // This supports legacy data or other game types if they share structure
          items.add(LookAndSayItem.fromJson(element));
        }
      }
    }

    return LookAndSayResponse(
      pageIndex: data?['pageIndex'] ?? 1,
      pageSize: data?['pageSize'] ?? 10,
      total: data?['total'] ?? 0,
      items: items,
    );
  }
}
