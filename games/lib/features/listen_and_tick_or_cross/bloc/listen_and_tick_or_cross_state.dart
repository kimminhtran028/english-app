import '../model/listen_and_tick_or_cross_model.dart';

abstract class ListenAndTickOrCrossState {}

class ListenAndTickOrCrossInitial extends ListenAndTickOrCrossState {}

class ListenAndTickOrCrossLoading extends ListenAndTickOrCrossState {}

class ListenAndTickOrCrossLoaded extends ListenAndTickOrCrossState {
  final List<ListenAndTickOrCrossItem> items;
  final int currentIndex;
  final AnswerStatus answerStatus;
  final bool? userAnswer;
  final bool isProcessing;

  ListenAndTickOrCrossLoaded({
    required this.items,
    required this.currentIndex,
    this.answerStatus = AnswerStatus.none,
    this.userAnswer,
    this.isProcessing = false,
  });

  ListenAndTickOrCrossItem get currentItem => items[currentIndex];

  ListenAndTickOrCrossLoaded copyWith({
    List<ListenAndTickOrCrossItem>? items,
    int? currentIndex,
    AnswerStatus? answerStatus,
    bool? userAnswer,
    bool setUserAnswerNull = false,
    bool? isProcessing,
  }) {
    return ListenAndTickOrCrossLoaded(
      items: items ?? this.items,
      currentIndex: currentIndex ?? this.currentIndex,
      answerStatus: answerStatus ?? this.answerStatus,
      userAnswer: setUserAnswerNull ? null : (userAnswer ?? this.userAnswer),
      isProcessing: isProcessing ?? this.isProcessing,
    );
  }
}

class ListenAndTickOrCrossError extends ListenAndTickOrCrossState {
  final String message;
  ListenAndTickOrCrossError(this.message);
}

class ListenAndTickOrCrossCompleted extends ListenAndTickOrCrossState {
  final int totalQuestions;
  final int correctAnswers;

  ListenAndTickOrCrossCompleted({
    required this.totalQuestions,
    required this.correctAnswers,
  });
}
