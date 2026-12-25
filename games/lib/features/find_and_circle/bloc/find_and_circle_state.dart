import 'package:equatable/equatable.dart';
import 'package:mingo_games/features/find_and_circle/model/find_and_circle_model.dart';
import 'package:mingo_games/utils/speech_evaluation_service.dart';

enum FindAndCircleAnswerStatus { selecting, correct, wrong }

enum FindAndCircleMicrophoneState { idle, listening, processing }

abstract class FindAndCircleState extends Equatable {
  const FindAndCircleState();

  @override
  List<Object?> get props => <Object?>[];
}

class FindAndCircleLoading extends FindAndCircleState {
  const FindAndCircleLoading();
}

class FindAndCircleLoaded extends FindAndCircleState {
  const FindAndCircleLoaded({
    required this.items,
    required this.currentItemIndex,
    required this.currentItem,
    this.selectedCells = const <FindAndCircleCell>[],
    this.answerStatus = FindAndCircleAnswerStatus.selecting,
    this.microphoneState = FindAndCircleMicrophoneState.idle,
    this.userAnswer = '',
    this.isMixMode = false,
    this.evaluationResult,
    this.overallScore,
    this.pronunciationScore,
    this.fluencyScore,
    this.integrityScore,
    this.rhythmScore,
    this.audioEvaluationUrl,
  });

  final List<FindAndCircleItem> items;
  final int currentItemIndex;
  final FindAndCircleItem currentItem;
  final List<FindAndCircleCell> selectedCells;
  final FindAndCircleAnswerStatus answerStatus;
  final FindAndCircleMicrophoneState microphoneState;
  final String userAnswer;
  final bool isMixMode;
  final List<SpeechEvalWord>? evaluationResult;
  final double? overallScore;
  final double? pronunciationScore;
  final double? fluencyScore;
  final double? integrityScore;
  final double? rhythmScore;
  final String? audioEvaluationUrl;

  bool get canSelect =>
      answerStatus == FindAndCircleAnswerStatus.selecting &&
      microphoneState == FindAndCircleMicrophoneState.idle;

  bool get isLastItem => currentItemIndex == items.length - 1;

  FindAndCircleLoaded copyWith({
    List<FindAndCircleItem>? items,
    int? currentItemIndex,
    FindAndCircleItem? currentItem,
    List<FindAndCircleCell>? selectedCells,
    FindAndCircleAnswerStatus? answerStatus,
    FindAndCircleMicrophoneState? microphoneState,
    String? userAnswer,
    bool? isMixMode,
    List<SpeechEvalWord>? evaluationResult,
    double? overallScore,
    double? pronunciationScore,
    double? fluencyScore,
    double? integrityScore,
    double? rhythmScore,
    String? audioEvaluationUrl,
    bool clearEvaluation = false,
  }) {
    return FindAndCircleLoaded(
      items: items ?? this.items,
      currentItemIndex: currentItemIndex ?? this.currentItemIndex,
      currentItem: currentItem ?? this.currentItem,
      selectedCells: selectedCells ?? this.selectedCells,
      answerStatus: answerStatus ?? this.answerStatus,
      microphoneState: microphoneState ?? this.microphoneState,
      userAnswer: userAnswer ?? this.userAnswer,
      isMixMode: isMixMode ?? this.isMixMode,
      evaluationResult:
          clearEvaluation ? null : evaluationResult ?? this.evaluationResult,
      overallScore: clearEvaluation ? null : overallScore ?? this.overallScore,
      pronunciationScore:
          clearEvaluation
              ? null
              : pronunciationScore ?? this.pronunciationScore,
      fluencyScore: clearEvaluation ? null : fluencyScore ?? this.fluencyScore,
      integrityScore:
          clearEvaluation ? null : integrityScore ?? this.integrityScore,
      rhythmScore: clearEvaluation ? null : rhythmScore ?? this.rhythmScore,
      audioEvaluationUrl:
          clearEvaluation
              ? null
              : audioEvaluationUrl ?? this.audioEvaluationUrl,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    items,
    currentItemIndex,
    currentItem,
    selectedCells,
    answerStatus,
    microphoneState,
    userAnswer,
    isMixMode,
    evaluationResult,
    overallScore,
    pronunciationScore,
    fluencyScore,
    integrityScore,
    rhythmScore,
    audioEvaluationUrl,
  ];
}

class FindAndCircleCompleted extends FindAndCircleState {
  const FindAndCircleCompleted({
    required this.totalQuestions,
    required this.correctAnswers,
  });

  final int totalQuestions;
  final int correctAnswers;

  @override
  List<Object?> get props => <Object?>[totalQuestions, correctAnswers];
}

class FindAndCircleError extends FindAndCircleState {
  const FindAndCircleError(this.message);

  final String message;

  @override
  List<Object?> get props => <Object?>[message];
}
