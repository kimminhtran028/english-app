class AnswerTheQuestionItem {
  final int gameItemId;
  final int gameId;
  final int? gameLessonId;
  final String? name;
  final String question;
  final String answer;
  final String? audio;
  final String? image;
  final String? description;
  final String? createdTime;
  final String? modifiedBy;
  final String? modifiedTime;

  AnswerTheQuestionItem({
    required this.gameItemId,
    required this.gameId,
    this.gameLessonId,
    this.name,
    required this.question,
    this.answer = '',
    this.audio,
    this.image,
    this.description,
    this.createdTime,
    this.modifiedBy,
    this.modifiedTime,
  });

  /// Creates a list of items by flattening content.items from a single listData entry.
  static List<AnswerTheQuestionItem> fromJsonList(Map<String, dynamic> json) {
    final content = json['content'] as Map<String, dynamic>? ?? {};
    final contentItems = content['items'] as List<dynamic>? ?? [];

    if (contentItems.isEmpty) return [];

    return contentItems.map((ci) {
      final item = ci as Map<String, dynamic>;
      
      // Get answer from multiple possible field names
      String answerText = item['sentence']?.toString() ?? '';
      if (answerText.isEmpty) {
        // Try alternative field names
        answerText = item['text']?.toString() ?? 
                    item['sentence']?.toString() ??
                    item['content']?.toString() ?? '';
      }
      
      return AnswerTheQuestionItem(
        gameItemId: json['gameItemId'] ?? 0,
        gameId: json['gameId'] ?? 0,
        gameLessonId: json['gameLessonId'],
        name: json['name']?.toString(),
        question: item['question']?.toString() ?? '',
        answer: answerText,
        audio: item['audio']?.toString(),
        image: item['image']?.toString(),
        description:
            item['description']?.toString() ?? json['description']?.toString(),
        createdTime: json['createdTime']?.toString(),
        modifiedBy: json['modifiedBy']?.toString(),
        modifiedTime: json['modifiedTime']?.toString(),
      );
    }).toList();
  }
}

class AnswerTheQuestionResponse {
  final int pageIndex;
  final int pageSize;
  final int total;
  final List<AnswerTheQuestionItem> items;

  AnswerTheQuestionResponse({
    required this.pageIndex,
    required this.pageSize,
    required this.total,
    required this.items,
  });

  factory AnswerTheQuestionResponse.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>?;
    final listData = data?['listData'] as List<dynamic>? ?? [];

    final items =
        listData
            .expand(
              (entry) => AnswerTheQuestionItem.fromJsonList(
                entry as Map<String, dynamic>,
              ),
            )
            .toList();

    return AnswerTheQuestionResponse(
      pageIndex: data?['pageIndex'] ?? 1,
      pageSize: data?['pageSize'] ?? 10,
      total: data?['total'] ?? 0,
      items: items,
    );
  }
}
