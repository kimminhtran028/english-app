import 'package:mingo_games/features/say_this_or_that/model/say_this_or_that_model.dart';
import 'package:mingo_games/utils/speech_evaluation_service.dart';

enum STTMicrophoneState { idle, listening, processing }

enum STTAnswerStatus { none, correct, incorrect }

abstract class SayThisOrThatState {}

class SayThisOrThatLoading extends SayThisOrThatState {}

class SayThisOrThatLoaded extends SayThisOrThatState {
  final List<SayThisOrThatItem> items;
  final int currentItemIndex;
  final SayThisOrThatItem currentItem;
  final String userAnswer;
  final STTMicrophoneState microphoneState;
  final STTAnswerStatus answerStatus;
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

  SayThisOrThatLoaded({
    required this.items,
    required this.currentItemIndex,
    required this.currentItem,
    this.userAnswer = '',
    this.microphoneState = STTMicrophoneState.idle,
    this.answerStatus = STTAnswerStatus.none,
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

  SayThisOrThatLoaded copyWith({
    List<SayThisOrThatItem>? items,
    int? currentItemIndex,
    SayThisOrThatItem? currentItem,
    String? userAnswer,
    STTMicrophoneState? microphoneState,
    STTAnswerStatus? answerStatus,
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
    return SayThisOrThatLoaded(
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

class SayThisOrThatCompleted extends SayThisOrThatState {
  final int totalQuestions;
  final int correctAnswers;

  SayThisOrThatCompleted({
    required this.totalQuestions,
    required this.correctAnswers,
  });
}

class SayThisOrThatError extends SayThisOrThatState {
  final String message;

  SayThisOrThatError(this.message);
}
