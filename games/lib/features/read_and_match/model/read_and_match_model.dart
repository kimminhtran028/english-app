class MatchPair {
  final String word;
  final String imagePath;
  final String? audio;

  const MatchPair({
    required this.word,
    required this.imagePath,
    this.audio,
  });

  factory MatchPair.fromJson(Map<String, dynamic> json) {
    return MatchPair(
      word: json['text']?.toString() ?? '',
      imagePath: json['image']?.toString() ?? '',
      audio: json['audio']?.toString(),
    );
  }
}

class ReadAndMatchItem {
  final int gameItemId;
  final int gameId;
  final int? gameLessonId;
  final String? name;
  final Map<String, dynamic> content;

  ReadAndMatchItem({
    required this.gameItemId,
    required this.gameId,
    this.gameLessonId,
    this.name,
    required this.content,
  });

  factory ReadAndMatchItem.fromJson(Map<String, dynamic> json) {
    return ReadAndMatchItem(
      gameItemId: json['gameItemId'] ?? 0,
      gameId: json['gameId'] ?? 0,
      gameLessonId: json['gameLessonId'],
      name: json['name'],
      content: json['content'] ?? {},
    );
  }

  List<MatchPair> get pairs {
    final items = content['items'] as List<dynamic>?;
    if (items == null) return [];
    return items
        .map((e) => MatchPair.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}

class ReadAndMatchResponse {
  final int pageIndex;
  final int pageSize;
  final int total;
  final List<ReadAndMatchItem> items;

  ReadAndMatchResponse({
    required this.pageIndex,
    required this.pageSize,
    required this.total,
    required this.items,
  });

  factory ReadAndMatchResponse.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>?;
    final listData = data?['listData'] as List<dynamic>? ?? [];

    return ReadAndMatchResponse(
      pageIndex: data?['pageIndex'] ?? 1,
      pageSize: data?['pageSize'] ?? 10,
      total: data?['total'] ?? 0,
      items: listData
          .map((item) =>
              ReadAndMatchItem.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }
}
