import '../model/find_my_name_model.dart';

abstract class FindMyNameState {}

class FindMyNameInitial extends FindMyNameState {}

class FindMyNameLoading extends FindMyNameState {}

class FindMyNameLoaded extends FindMyNameState {
  final List<WordQuestion> questions;
  final int currentQuestionIndex;
  final WordQuestion currentQuestion;
  final AnswerStatus answerStatus;
  final AnswerOption? selectedOption;
  final bool isProcessing;
  final GameProgress progress;
  final bool isLoadingMore;
  final int totalLoaded;

  FindMyNameLoaded({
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

  FindMyNameLoaded copyWith({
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
    return FindMyNameLoaded(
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

class FindMyNameError extends FindMyNameState {
  final String message;
  
  FindMyNameError(this.message);
}

class FindMyNameCompleted extends FindMyNameState {
  final int totalQuestions;
  final int correctAnswers;
  
  FindMyNameCompleted({
    required this.totalQuestions,
    required this.correctAnswers,
  });
}

