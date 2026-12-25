class ListenTheSentenceAndTickTheCorrectPictureItem {
  final int id;
  final int gameId;
  final int gameLessonId;
  final String word;
  final String transcription;
  final String question;
  final String audio;
  final List<String> options;
  final List<String> optionAudios;
  final int answer;
  final List<int> shuffled;
  final String hint;
  final String difficulty;

  ListenTheSentenceAndTickTheCorrectPictureItem({
    required this.id,
    required this.gameId,
    required this.gameLessonId,
    required this.word,
    required this.transcription,
    required this.question,
    required this.audio,
    required this.options,
    required this.optionAudios,
    required this.answer,
    required this.shuffled,
    required this.hint,
    required this.difficulty,
  });

  factory ListenTheSentenceAndTickTheCorrectPictureItem.fromJson(
      Map<String, dynamic> json) {
    final content = json['content'] as Map<String, dynamic>? ?? {};

    final rawOptions = content['options'] as List<dynamic>? ?? [];
    final List<String> imageOptions = [];
    final List<String> audioOptions = [];
    for (final opt in rawOptions) {
      if (opt is Map) {
        imageOptions.add(opt['image']?.toString() ?? '');
        audioOptions.add(opt['audio']?.toString() ?? '');
      } else if (opt is String) {
        imageOptions.add(opt);
        audioOptions.add('');
      }
    }

    final int answerIdx = content['answer'] as int? ?? 0;
    // Question audio: top-level field if present, otherwise use correct option's audio
    String questionAudio = content['audio']?.toString() ?? '';
    if (questionAudio.isEmpty && answerIdx < audioOptions.length) {
      questionAudio = audioOptions[answerIdx];
    }

    return ListenTheSentenceAndTickTheCorrectPictureItem(
      id: json['gameItemId'] as int? ?? 0,
      gameId: json['gameId'] as int? ?? 0,
      gameLessonId: json['gameLessonId'] as int? ?? 0,
      word: content['word']?.toString() ?? '',
      transcription: content['transcription']?.toString() ?? '',
      question: content['question']?.toString() ?? '',
      audio: questionAudio,
      options: imageOptions,
      optionAudios: audioOptions,
      answer: answerIdx,
      shuffled: (content['shuffled'] as List<dynamic>?)
              ?.map((e) => e as int)
              .toList() ??
          [],
      hint: content['hint']?.toString() ?? '',
      difficulty: content['difficulty']?.toString() ?? '',
    );
  }
}

class ListenTheSentenceAndTickTheCorrectPictureResponse {
  final int pageIndex;
  final int pageSize;
  final int total;
  final List<ListenTheSentenceAndTickTheCorrectPictureItem> items;

  ListenTheSentenceAndTickTheCorrectPictureResponse({
    required this.pageIndex,
    required this.pageSize,
    required this.total,
    required this.items,
  });

  factory ListenTheSentenceAndTickTheCorrectPictureResponse.fromJson(
      Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>?;
    final listData = data?['listData'] as List<dynamic>? ?? [];
    return ListenTheSentenceAndTickTheCorrectPictureResponse(
      pageIndex: data?['pageIndex'] as int? ?? 1,
      pageSize: data?['pageSize'] as int? ?? 10,
      total: data?['total'] as int? ?? 0,
      items: listData
          .map(
            (item) => ListenTheSentenceAndTickTheCorrectPictureItem.fromJson(
              item as Map<String, dynamic>,
            ),
          )
          .toList(),
    );
  }
}
