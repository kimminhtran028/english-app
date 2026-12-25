import '../model/match_the_shadow_model.dart';

abstract class MatchTheShadowState {}

class MatchTheShadowInitial extends MatchTheShadowState {}

class MatchTheShadowLoading extends MatchTheShadowState {}

class MatchTheShadowLoaded extends MatchTheShadowState {
  final List<WordQuestion> questions;
  final int currentQuestionIndex;
  final WordQuestion currentQuestion;
  final AnswerStatus answerStatus;
  final AnswerOption? selectedOption;
  final bool isProcessing;
  final GameProgress progress;
  final bool isLoadingMore;
  final int totalLoaded;
  final bool showCongrats;

  MatchTheShadowLoaded({
    required this.questions,
    required this.currentQuestionIndex,
    required this.currentQuestion,
    required this.answerStatus,
    this.selectedOption,
    this.isProcessing = false,
    required this.progress,
    this.isLoadingMore = false,
    this.totalLoaded = 0,
    this.showCongrats = false,
  });

  MatchTheShadowLoaded copyWith({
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
    bool? showCongrats,
  }) {
    return MatchTheShadowLoaded(
      questions: questions ?? this.questions,
      currentQuestionIndex: currentQuestionIndex ?? this.currentQuestionIndex,
      currentQuestion: currentQuestion ?? this.currentQuestion,
      answerStatus: answerStatus ?? this.answerStatus,
      selectedOption: setSelectedOptionNull ? null : (selectedOption ?? this.selectedOption),
      isProcessing: isProcessing ?? this.isProcessing,
      progress: progress ?? this.progress,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      totalLoaded: totalLoaded ?? this.totalLoaded,
      showCongrats: showCongrats ?? false,
    );
  }
}

class MatchTheShadowError extends MatchTheShadowState {
  final String message;
  
  MatchTheShadowError(this.message);
}

class MatchTheShadowCompleted extends MatchTheShadowState {
  final int totalQuestions;
  final int correctAnswers;
  
  MatchTheShadowCompleted({
    required this.totalQuestions,
    required this.correctAnswers,
  });
}


