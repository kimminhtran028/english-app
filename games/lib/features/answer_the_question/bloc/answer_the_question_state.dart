import 'package:mingo_games/features/answer_the_question/model/answer_the_question_model.dart';
import 'package:mingo_games/utils/speech_evaluation_service.dart';

enum ATQMicrophoneState { idle, listening, processing }

enum ATQAnswerStatus { none, correct, incorrect }

abstract class AnswerTheQuestionState {}

class AnswerTheQuestionLoading extends AnswerTheQuestionState {}

class AnswerTheQuestionLoaded extends AnswerTheQuestionState {
  final List<AnswerTheQuestionItem> items;
  final int currentItemIndex;
  final AnswerTheQuestionItem currentItem;
  final String userAnswer;
  final ATQMicrophoneState microphoneState;
  final ATQAnswerStatus answerStatus;
  final bool isListening;
  final String animationKey;
  final bool isMixMode;
  final List<SpeechEvalWord>? evaluationResult;
  final bool isPlayingAudio;
  final double? overallScore;
  final double? pronunciationScore;
  final double? fluencyScore;
  final double? integrityScore;
  final double? rhythmScore;
  final String? audioEvaluationUrl;

  AnswerTheQuestionLoaded({
    required this.items,
    required this.currentItemIndex,
    required this.currentItem,
    this.userAnswer = '',
    this.microphoneState = ATQMicrophoneState.idle,
    this.answerStatus = ATQAnswerStatus.none,
    this.isListening = false,
    this.animationKey = '',
    this.isMixMode = false,
    this.evaluationResult,
    this.isPlayingAudio = false,
    this.overallScore,
    this.pronunciationScore,
    this.fluencyScore,
    this.integrityScore,
    this.rhythmScore,
    this.audioEvaluationUrl,
  });

  AnswerTheQuestionLoaded copyWith({
    List<AnswerTheQuestionItem>? items,
    int? currentItemIndex,
    AnswerTheQuestionItem? currentItem,
    String? userAnswer,
    ATQMicrophoneState? microphoneState,
    ATQAnswerStatus? answerStatus,
    bool? isListening,
    String? animationKey,
    bool? isMixMode,
    List<SpeechEvalWord>? evaluationResult,
    bool? isPlayingAudio,
    double? overallScore,
    double? pronunciationScore,
    double? fluencyScore,
    double? integrityScore,
    double? rhythmScore,
    String? audioEvaluationUrl,
  }) {
    return AnswerTheQuestionLoaded(
      items: items ?? this.items,
      currentItemIndex: currentItemIndex ?? this.currentItemIndex,
      currentItem: currentItem ?? this.currentItem,
      userAnswer: userAnswer ?? this.userAnswer,
      microphoneState: microphoneState ?? this.microphoneState,
      answerStatus: answerStatus ?? this.answerStatus,
      isListening: isListening ?? this.isListening,
      animationKey: animationKey ?? this.animationKey,
      isMixMode: isMixMode ?? this.isMixMode,
      evaluationResult: evaluationResult ?? this.evaluationResult,
      isPlayingAudio: isPlayingAudio ?? this.isPlayingAudio,
      overallScore: overallScore ?? this.overallScore,
      pronunciationScore: pronunciationScore ?? this.pronunciationScore,
      fluencyScore: fluencyScore ?? this.fluencyScore,
      integrityScore: integrityScore ?? this.integrityScore,
      rhythmScore: rhythmScore ?? this.rhythmScore,
      audioEvaluationUrl: audioEvaluationUrl ?? this.audioEvaluationUrl,
    );
  }
}

class AnswerTheQuestionCompleted extends AnswerTheQuestionState {
  final int totalQuestions;
  final int correctAnswers;

  AnswerTheQuestionCompleted({
    required this.totalQuestions,
    required this.correctAnswers,
  });
}

class AnswerTheQuestionError extends AnswerTheQuestionState {
  final String message;

  AnswerTheQuestionError(this.message);
}
