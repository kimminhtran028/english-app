import '../model/match_the_picture_model.dart';

abstract class MatchThePictureState {}

class MatchThePictureInitial extends MatchThePictureState {}

class MatchThePictureLoading extends MatchThePictureState {}

class MatchThePictureLoaded extends MatchThePictureState {
  final List<WordQuestion> questions;
  final int currentQuestionIndex;
  final WordQuestion currentQuestion;
  final AnswerStatus answerStatus;
  final AnswerOption? selectedOption;
  final bool isProcessing;
  final GameProgress progress;
  final bool isLoadingMore;
  final int totalLoaded;

  MatchThePictureLoaded({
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

  MatchThePictureLoaded copyWith({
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
    return MatchThePictureLoaded(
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

class MatchThePictureError extends MatchThePictureState {
  final String message;
  
  MatchThePictureError(this.message);
}

class MatchThePictureCompleted extends MatchThePictureState {
  final int totalQuestions;
  final int correctAnswers;
  
  MatchThePictureCompleted({
    required this.totalQuestions,
    required this.correctAnswers,
  });
}
