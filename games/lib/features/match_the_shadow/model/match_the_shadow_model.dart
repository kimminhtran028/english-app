class AnswerOption {
  final String imagePath;
  final bool isCorrect;
  final String? audio;

  const AnswerOption({
    required this.imagePath,
    required this.isCorrect,
    this.audio,
  });

  AnswerOption copyWith({
    String? imagePath,
    bool? isCorrect,
    String? audio,
  }) {
    return AnswerOption(
      imagePath: imagePath ?? this.imagePath,
      isCorrect: isCorrect ?? this.isCorrect,
      audio: audio ?? this.audio,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AnswerOption &&
        other.imagePath == imagePath &&
        other.isCorrect == isCorrect &&
        other.audio == audio;
  }

  @override
  int get hashCode => imagePath.hashCode ^ isCorrect.hashCode ^ (audio?.hashCode ?? 0);
}

class WordQuestion {
  final String questionImagePath;
  final String word;
  final String phonetic;
  final String? audio;
  final List<AnswerOption> answers;

  const WordQuestion({
    required this.questionImagePath,
    required this.word,
    required this.phonetic,
    this.audio,
    required this.answers,
  });

  WordQuestion copyWith({
    String? questionImagePath,
    String? word,
    String? phonetic,
    String? audio,
    List<AnswerOption>? answers,
  }) {
    return WordQuestion(
      questionImagePath: questionImagePath ?? this.questionImagePath,
      word: word ?? this.word,
      phonetic: phonetic ?? this.phonetic,
      audio: audio ?? this.audio,
      answers: answers ?? this.answers,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is WordQuestion &&
        other.questionImagePath == questionImagePath &&
        other.word == word &&
        other.phonetic == phonetic &&
        other.audio == audio &&
        other.answers == answers;
  }

  @override
  int get hashCode =>
      questionImagePath.hashCode ^ word.hashCode ^ phonetic.hashCode ^ (audio?.hashCode ?? 0) ^ answers.hashCode;
}

enum AnswerStatus { playing, correct, wrong }

class GameProgress {
  final int currentQuestionIndex;
  final int totalQuestions;
  final bool isCompleted;

  const GameProgress({
    required this.currentQuestionIndex,
    required this.totalQuestions,
    this.isCompleted = false,
  });

  GameProgress copyWith({
    int? currentQuestionIndex,
    int? totalQuestions,
    bool? isCompleted,
  }) {
    return GameProgress(
      currentQuestionIndex: currentQuestionIndex ?? this.currentQuestionIndex,
      totalQuestions: totalQuestions ?? this.totalQuestions,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  double get progress => totalQuestions > 0 ? currentQuestionIndex / totalQuestions : 0.0;
}


