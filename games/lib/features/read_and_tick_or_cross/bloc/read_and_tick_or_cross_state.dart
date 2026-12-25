import '../model/read_and_tick_or_cross_model.dart';

abstract class ReadAndTickOrCrossState {}

class ReadAndTickOrCrossInitial extends ReadAndTickOrCrossState {}

class ReadAndTickOrCrossLoading extends ReadAndTickOrCrossState {}

class ReadAndTickOrCrossLoaded extends ReadAndTickOrCrossState {
  final List<ReadAndTickOrCrossItem> items;
  final int currentIndex;
  final AnswerStatus answerStatus;
  final bool? userAnswer;
  final bool isProcessing;

  ReadAndTickOrCrossLoaded({
    required this.items,
    required this.currentIndex,
    this.answerStatus = AnswerStatus.none,
    this.userAnswer,
    this.isProcessing = false,
  });

  ReadAndTickOrCrossItem get currentItem => items[currentIndex];

  ReadAndTickOrCrossLoaded copyWith({
    List<ReadAndTickOrCrossItem>? items,
    int? currentIndex,
    AnswerStatus? answerStatus,
    bool? userAnswer,
    bool setUserAnswerNull = false,
    bool? isProcessing,
  }) {
    return ReadAndTickOrCrossLoaded(
      items: items ?? this.items,
      currentIndex: currentIndex ?? this.currentIndex,
      answerStatus: answerStatus ?? this.answerStatus,
      userAnswer: setUserAnswerNull ? null : (userAnswer ?? this.userAnswer),
      isProcessing: isProcessing ?? this.isProcessing,
    );
  }
}

class ReadAndTickOrCrossError extends ReadAndTickOrCrossState {
  final String message;
  ReadAndTickOrCrossError(this.message);
}

class ReadAndTickOrCrossCompleted extends ReadAndTickOrCrossState {
  final int totalQuestions;
  final int correctAnswers;

  ReadAndTickOrCrossCompleted({
    required this.totalQuestions,
    required this.correctAnswers,
  });
}
