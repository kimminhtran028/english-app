import '../model/lets_count_model.dart';

abstract class LetsCountState {}

class LetsCountInitial extends LetsCountState {}

class LetsCountLoading extends LetsCountState {}

class LetsCountLoaded extends LetsCountState {
  final List<CountQuestion> questions;
  final int currentQuestionIndex;
  final CountQuestion currentQuestion;
  final AnswerStatus answerStatus;
  final AnswerOption? selectedOption;
  final bool isProcessing;
  final GameProgress progress;
  final bool isLoadingMore;
  final int totalLoaded;

  LetsCountLoaded({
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

  LetsCountLoaded copyWith({
    List<CountQuestion>? questions,
    int? currentQuestionIndex,
    CountQuestion? currentQuestion,
    AnswerStatus? answerStatus,
    AnswerOption? selectedOption,
    bool setSelectedOptionNull = false,
    bool? isProcessing,
    GameProgress? progress,
    bool? isLoadingMore,
    int? totalLoaded,
  }) {
    return LetsCountLoaded(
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

class LetsCountError extends LetsCountState {
  final String message;
  
  LetsCountError(this.message);
}

class LetsCountCompleted extends LetsCountState {
  final int totalQuestions;
  final int correctAnswers;
  
  LetsCountCompleted({
    required this.totalQuestions,
    required this.correctAnswers,
  });
}

