class ListenAndBuildSentenceItem {
  final int gameItemId;
  final int gameId;
  final String? name;
  final Map<String, dynamic> content;

  ListenAndBuildSentenceItem({
    required this.gameItemId,
    required this.gameId,
    this.name,
    required this.content,
  });

  factory ListenAndBuildSentenceItem.fromJson(Map<String, dynamic> json) {
    return ListenAndBuildSentenceItem(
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

class ListenAndBuildSentenceResponse {
  final int pageIndex;
  final int pageSize;
  final int total;
  final List<ListenAndBuildSentenceItem> items;

  ListenAndBuildSentenceResponse({
    required this.pageIndex,
    required this.pageSize,
    required this.total,
    required this.items,
  });

  factory ListenAndBuildSentenceResponse.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>?;
    final listData = data?['listData'] as List<dynamic>? ?? [];

    return ListenAndBuildSentenceResponse(
      pageIndex: data?['pageIndex'] ?? 1,
      pageSize: data?['pageSize'] ?? 10,
      total: data?['total'] ?? 0,
      items:
          listData
              .map(
                (item) =>
                    ListenAndBuildSentenceItem.fromJson(item as Map<String, dynamic>),
              )
              .toList(),
    );
  }
}




