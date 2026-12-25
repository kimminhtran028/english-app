class TranslateGameItem {
  final int gameItemId;
  final int gameId;
  final String? name;
  final Map<String, dynamic> content;

  TranslateGameItem({
    required this.gameItemId,
    required this.gameId,
    this.name,
    required this.content,
  });

  factory TranslateGameItem.fromJson(Map<String, dynamic> json) {
    return TranslateGameItem(
      gameItemId: json['gameItemId'] ?? 0,
      gameId: json['gameId'] ?? 0,
      name: json['name'],
      content: json['content'] ?? {},
    );
  }

  // Extract English sentence from content
  String get sample => content['sample'] ?? '';

  // Extract Vietnamese words to be arranged from content
  List<String> get separate {
    // API uses "seperate" (misspelled) instead of "separate"
    final separateData = content['seperate'] ?? content['separate'];
    if (separateData is List) {
      return separateData.map((e) => e.toString()).toList();
    }
    return [];
  }

  // Extract hint from content
  String? get hint => content['hint'];

  // Extract audio URL from content
  String? get audio => content['audio'];

  // Extract difficulty from content
  String get difficulty => content['difficulty'] ?? 'easy';
}

class TranslateGameResponse {
  final int pageIndex;
  final int pageSize;
  final int total;
  final List<TranslateGameItem> items;

  TranslateGameResponse({
    required this.pageIndex,
    required this.pageSize,
    required this.total,
    required this.items,
  });

  factory TranslateGameResponse.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>?;
    final listData = data?['listData'] as List<dynamic>? ?? [];

    return TranslateGameResponse(
      pageIndex: data?['pageIndex'] ?? 1,
      pageSize: data?['pageSize'] ?? 10,
      total: data?['total'] ?? 0,
      items:
          listData
              .map(
                (item) =>
                    TranslateGameItem.fromJson(item as Map<String, dynamic>),
              )
              .toList(),
    );
  }
}
