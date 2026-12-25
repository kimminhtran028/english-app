class AnswerOption {
  final int number;
  final bool isCorrect;
  final String? audioUrl;

  const AnswerOption({
    required this.number,
    required this.isCorrect,
    this.audioUrl,
  });

  AnswerOption copyWith({
    int? number,
    bool? isCorrect,
    String? audioUrl,
  }) {
    return AnswerOption(
      number: number ?? this.number,
      isCorrect: isCorrect ?? this.isCorrect,
      audioUrl: audioUrl ?? this.audioUrl,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AnswerOption &&
        other.number == number &&
        other.isCorrect == isCorrect;
  }

  @override
  int get hashCode => number.hashCode ^ isCorrect.hashCode;
}

class CountQuestion {
  final String questionImagePath;
  final int itemCount;
  final List<AnswerOption> answers;
  final String? audioUrl;

  const CountQuestion({
    required this.questionImagePath,
    required this.itemCount,
    required this.answers,
    this.audioUrl,
  });

  CountQuestion copyWith({
    String? questionImagePath,
    int? itemCount,
    List<AnswerOption>? answers,
    String? audioUrl,
  }) {
    return CountQuestion(
      questionImagePath: questionImagePath ?? this.questionImagePath,
      itemCount: itemCount ?? this.itemCount,
      answers: answers ?? this.answers,
      audioUrl: audioUrl ?? this.audioUrl,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CountQuestion &&
        other.questionImagePath == questionImagePath &&
        other.itemCount == itemCount &&
        other.answers == answers &&
        other.audioUrl == audioUrl;
  }

  @override
  int get hashCode =>
      questionImagePath.hashCode ^
      itemCount.hashCode ^
      answers.hashCode ^
      (audioUrl?.hashCode ?? 0);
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

