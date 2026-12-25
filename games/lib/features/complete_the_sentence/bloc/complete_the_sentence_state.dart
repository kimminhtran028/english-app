import 'package:mingo_games/features/complete_the_sentence/model/complete_the_sentence_model.dart';
import 'package:mingo_games/utils/speech_evaluation_service.dart';

enum MicrophoneState {
  idle,
  listening,
  processing,
}

enum AnswerStatus {
  none,
  correct,
  incorrect,
}

abstract class CompleteTheSentenceState {}

class CompleteTheSentenceLoading extends CompleteTheSentenceState {}

class CompleteTheSentenceLoaded extends CompleteTheSentenceState {
  final List<CompleteTheSentenceItem> items;
  final int currentItemIndex;
  final CompleteTheSentenceItem currentItem;
  final String userAnswer;
  final MicrophoneState microphoneState;
  final AnswerStatus answerStatus;
  final bool isListening;
  final String animationKey;
  final bool isMixMode;
  final List<SpeechEvalWord>? evaluationResult;
  final double? overallScore;
  final double? pronunciationScore;
  final double? fluencyScore;
  final double? integrityScore;
  final double? rhythmScore;
  final String? audioEvaluationUrl;

  CompleteTheSentenceLoaded({
    required this.items,
    required this.currentItemIndex,
    required this.currentItem,
    this.userAnswer = '',
    this.microphoneState = MicrophoneState.idle,
    this.answerStatus = AnswerStatus.none,
    this.isListening = false,
    this.animationKey = '',
    this.isMixMode = false,
    this.evaluationResult,
    this.overallScore,
    this.pronunciationScore,
    this.fluencyScore,
    this.integrityScore,
    this.rhythmScore,
    this.audioEvaluationUrl,
  });

  CompleteTheSentenceLoaded copyWith({
    List<CompleteTheSentenceItem>? items,
    int? currentItemIndex,
    CompleteTheSentenceItem? currentItem,
    String? userAnswer,
    MicrophoneState? microphoneState,
    AnswerStatus? answerStatus,
    bool? isListening,
    String? animationKey,
    bool? isMixMode,
    List<SpeechEvalWord>? evaluationResult,
    double? overallScore,
    double? pronunciationScore,
    double? fluencyScore,
    double? integrityScore,
    double? rhythmScore,
    String? audioEvaluationUrl,
  }) {
    return CompleteTheSentenceLoaded(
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
      overallScore: overallScore ?? this.overallScore,
      pronunciationScore: pronunciationScore ?? this.pronunciationScore,
      fluencyScore: fluencyScore ?? this.fluencyScore,
      integrityScore: integrityScore ?? this.integrityScore,
      rhythmScore: rhythmScore ?? this.rhythmScore,
      audioEvaluationUrl: audioEvaluationUrl ?? this.audioEvaluationUrl,
    );
  }
}

class CompleteTheSentenceCompleted extends CompleteTheSentenceState {
  final int totalQuestions;
  final int correctAnswers;

  CompleteTheSentenceCompleted({
    required this.totalQuestions,
    required this.correctAnswers,
  });
}

class CompleteTheSentenceError extends CompleteTheSentenceState {
  final String message;

  CompleteTheSentenceError(this.message);
}
