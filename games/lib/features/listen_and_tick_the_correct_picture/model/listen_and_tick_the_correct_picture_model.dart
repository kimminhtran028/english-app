class ListenAndTickTheCorrectPictureItem {
  final int id;
  final int gameId;
  final int gameLessonId;
  final String word;
  final String transcription;
  final String question;
  final String audio;
  final List<String> options;
  final int answer;
  final List<int> shuffled;
  final String hint;
  final String difficulty;

  ListenAndTickTheCorrectPictureItem({
    required this.id,
    required this.gameId,
    required this.gameLessonId,
    required this.word,
    required this.transcription,
    required this.question,
    required this.audio,
    required this.options,
    required this.answer,
    required this.shuffled,
    required this.hint,
    required this.difficulty,
  });

  factory ListenAndTickTheCorrectPictureItem.fromJson(
      Map<String, dynamic> json) {
    final content = json['content'] as Map<String, dynamic>? ?? {};
    return ListenAndTickTheCorrectPictureItem(
      id: json['gameItemId'] as int? ?? 0,
      gameId: json['gameId'] as int? ?? 0,
      gameLessonId: json['gameLessonId'] as int? ?? 0,
      word: content['word']?.toString() ?? '',
      transcription: content['transcription']?.toString() ?? '',
      question: content['question']?.toString() ?? '',
      audio: content['audio']?.toString() ?? '',
      options: (content['options'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      answer: content['answer'] as int? ?? 0,
      shuffled: (content['shuffled'] as List<dynamic>?)
              ?.map((e) => e as int)
              .toList() ??
          [],
      hint: content['hint']?.toString() ?? '',
      difficulty: content['difficulty']?.toString() ?? '',
    );
  }
}

class ListenAndTickTheCorrectPictureResponse {
  final int pageIndex;
  final int pageSize;
  final int total;
  final List<ListenAndTickTheCorrectPictureItem> items;

  ListenAndTickTheCorrectPictureResponse({
    required this.pageIndex,
    required this.pageSize,
    required this.total,
    required this.items,
  });

  factory ListenAndTickTheCorrectPictureResponse.fromJson(
      Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>?;
    final listData = data?['listData'] as List<dynamic>? ?? [];
    return ListenAndTickTheCorrectPictureResponse(
      pageIndex: data?['pageIndex'] as int? ?? 1,
      pageSize: data?['pageSize'] as int? ?? 10,
      total: data?['total'] as int? ?? 0,
      items: listData
          .map(
            (item) => ListenAndTickTheCorrectPictureItem.fromJson(
              item as Map<String, dynamic>,
            ),
          )
          .toList(),
    );
  }
}
