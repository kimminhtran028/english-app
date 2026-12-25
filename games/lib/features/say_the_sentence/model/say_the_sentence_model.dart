class SayTheSentenceItem {
  final int gameItemId;
  final int gameId;
  final int? gameLessonId;
  final String? name;
  final Map<String, dynamic> content;

  SayTheSentenceItem({
    required this.gameItemId,
    required this.gameId,
    this.gameLessonId,
    this.name,
    required this.content,
  });

  factory SayTheSentenceItem.fromJson(Map<String, dynamic> json) {
    return SayTheSentenceItem(
      gameItemId: json['gameItemId'] ?? 0,
      gameId: json['gameId'] ?? 0,
      gameLessonId: json['gameLessonId'],
      name: json['name'],
      content: json['content'] ?? {},
    );
  }

  String get sentence => content['sentence']?.toString() ?? '';

  List<String> get answers {
    final s = sentence.trim();
    return s.isNotEmpty ? [s] : [];
  }

  /// Image URL.
  String? get sample => content['sample']?.toString();

  /// Audio URL.
  String? get audio => content['audio']?.toString();
}

class SayTheSentenceResponse {
  final int pageIndex;
  final int pageSize;
  final int total;
  final List<SayTheSentenceItem> items;

  SayTheSentenceResponse({
    required this.pageIndex,
    required this.pageSize,
    required this.total,
    required this.items,
  });

  factory SayTheSentenceResponse.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>?;
    final listData = data?['listData'] as List<dynamic>? ?? [];

    return SayTheSentenceResponse(
      pageIndex: data?['pageIndex'] ?? 1,
      pageSize: data?['pageSize'] ?? 10,
      total: data?['total'] ?? 0,
      items: listData
          .map((item) => SayTheSentenceItem.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }
}
