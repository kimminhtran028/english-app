class WordGameItem {
  final int gameItemId;
  final int gameId;
  final String? name;
  final Map<String, dynamic> content;

  WordGameItem({
    required this.gameItemId,
    required this.gameId,
    this.name,
    required this.content,
  });

  factory WordGameItem.fromJson(Map<String, dynamic> json) {
    return WordGameItem(
      gameItemId: json['gameItemId'] ?? 0,
      gameId: json['gameId'] ?? 0,
      name: json['name'],
      content: json['content'] ?? {},
    );
  }

  // Extract word from content
  String get word => content['word'] ?? '';

  // Extract transcription from content
  String get transcription => content['transcription'] ?? '';

  // Extract shuffled letters from content
  List<String> get shuffled {
    final shuffledData = content['shuffled'];
    if (shuffledData is List) {
      return shuffledData.map((e) => e.toString()).toList();
    }
    return [];
  }

  // Extract correct order from content
  List<String> get correctOrder {
    final orderData = content['correct_order'];
    if (orderData is List) {
      return orderData.map((e) => e.toString()).toList();
    }
    return [];
  }

  // Extract hint from content
  String? get hint => content['hint'];

  // Extract sample image URL from content
  String? get sample => content['sample'];

  // Extract audio URL from content
  String? get audio => content['audio'];

  // Extract difficulty from content
  String get difficulty => content['difficulty'] ?? 'easy';
}

class WordGameResponse {
  final int pageIndex;
  final int pageSize;
  final int total;
  final List<WordGameItem> items;

  WordGameResponse({
    required this.pageIndex,
    required this.pageSize,
    required this.total,
    required this.items,
  });

  factory WordGameResponse.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>?;
    final listData = data?['listData'] as List<dynamic>? ?? [];

    return WordGameResponse(
      pageIndex: data?['pageIndex'] ?? 1,
      pageSize: data?['pageSize'] ?? 10,
      total: data?['total'] ?? 0,
      items:
          listData
              .map(
                (item) => WordGameItem.fromJson(item as Map<String, dynamic>),
              )
              .toList(),
    );
  }
}
