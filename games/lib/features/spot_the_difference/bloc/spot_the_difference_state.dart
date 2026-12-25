import '../model/spot_the_difference_model.dart';

abstract class SpotTheDifferenceState {}

class SpotTheDifferenceInitial extends SpotTheDifferenceState {}

class SpotTheDifferenceLoading extends SpotTheDifferenceState {}

class SpotTheDifferenceLoaded extends SpotTheDifferenceState {
  final List<WordQuestion> questions;
  final int currentQuestionIndex;
  final WordQuestion currentQuestion;
  final AnswerStatus answerStatus;
  final AnswerOption? selectedOption;
  final bool isProcessing;
  final GameProgress progress;
  final bool isLoadingMore;
  final int totalLoaded;

  SpotTheDifferenceLoaded({
    required this.questions,
    required this.currentQuestionIndex,
    required this.currentQuestion,
    required this.answerStatus,
    this.selectedOption,
    this.isProcessing = false,
    required this.progress,
    this.isLoadingMore = false,
    this.totalLoaded = 0,
  });

  SpotTheDifferenceLoaded copyWith({
    List<WordQuestion>? questions,
    int? currentQuestionIndex,
    WordQuestion? currentQuestion,
    AnswerStatus? answerStatus,
    AnswerOption? selectedOption,
    bool setSelectedOptionNull = false,
    bool? isProcessing,
    GameProgress? progress,
    bool? isLoadingMore,
    int? totalLoaded,
  }) {
    return SpotTheDifferenceLoaded(
      questions: questions ?? this.questions,
      currentQuestionIndex: currentQuestionIndex ?? this.currentQuestionIndex,
      currentQuestion: currentQuestion ?? this.currentQuestion,
      answerStatus: answerStatus ?? this.answerStatus,
      selectedOption: setSelectedOptionNull ? null : (selectedOption ?? this.selectedOption),
      isProcessing: isProcessing ?? this.isProcessing,
      progress: progress ?? this.progress,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      totalLoaded: totalLoaded ?? this.totalLoaded,
    );
  }
}

class SpotTheDifferenceError extends SpotTheDifferenceState {
  final String message;
  
  SpotTheDifferenceError(this.message);
}

class SpotTheDifferenceCompleted extends SpotTheDifferenceState {
  final int totalQuestions;
  final int correctAnswers;
  
  SpotTheDifferenceCompleted({
    required this.totalQuestions,
    required this.correctAnswers,
  });
}

