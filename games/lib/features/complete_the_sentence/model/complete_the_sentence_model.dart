/// Một đoạn trong câu: text (hiển thị) hoặc input (ô trống).
class ContentSegment {
  final String type;
  final String value;

  ContentSegment({required this.type, required this.value});

  factory ContentSegment.fromJson(Map<String, dynamic> json) {
    return ContentSegment(
      type: json['type']?.toString() ?? 'text',
      value: json['value']?.toString() ?? '',
    );
  }
}

class CompleteTheSentenceItem {
  final int gameItemId;
  final int gameId;
  final int? gameLessonId;
  final String? name;
  final Map<String, dynamic> content;

  CompleteTheSentenceItem({
    required this.gameItemId,
    required this.gameId,
    this.gameLessonId,
    this.name,
    required this.content,
  });

  factory CompleteTheSentenceItem.fromJson(Map<String, dynamic> json) {
    return CompleteTheSentenceItem(
      gameItemId: json['gameItemId'] ?? 0,
      gameId: json['gameId'] ?? 0,
      gameLessonId: json['gameLessonId'],
      name: json['name'],
      content: json['content'] ?? {},
    );
  }

  /// Danh sách segments từ content (type: text | input, value: string).
  List<ContentSegment> get segments {
    final list = content['segments'] as List<dynamic>?;
    if (list == null) return [];
    return list
        .map((e) => ContentSegment.fromJson(
              (e as Map<String, dynamic>? ?? {}),
            ))
        .toList();
  }

  /// Phần câu trước ô trống: nối các segment type=='text' trước segment type=='input' đầu tiên.
  String get sentencePrefix {
    final buffer = StringBuffer();
    for (final s in segments) {
      if (s.type == 'input') break;
      if (s.type == 'text') buffer.write(s.value);
    }
    return buffer.toString();
  }

  /// Danh sách đáp án đúng: toàn bộ content['answers'].
  List<String> get answers {
    final list = content['answers'] as List<dynamic>?;
    if (list == null) return [];
    return list
        .map((e) => e.toString().trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  /// URL/đường dẫn ảnh mẫu.
  String? get sample => content['sample']?.toString();

  /// URL/đường dẫn audio (nếu có).
  String? get audio => content['audio']?.toString();
}

class CompleteTheSentenceResponse {
  final int pageIndex;
  final int pageSize;
  final int total;
  final List<CompleteTheSentenceItem> items;

  CompleteTheSentenceResponse({
    required this.pageIndex,
    required this.pageSize,
    required this.total,
    required this.items,
  });

  factory CompleteTheSentenceResponse.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>?;
    final listData = data?['listData'] as List<dynamic>? ?? [];

    return CompleteTheSentenceResponse(
      pageIndex: data?['pageIndex'] ?? 1,
      pageSize: data?['pageSize'] ?? 10,
      total: data?['total'] ?? 0,
      items: listData
          .map(
            (item) => CompleteTheSentenceItem.fromJson(
              item as Map<String, dynamic>,
            ),
          )
          .toList(),
    );
  }
}
