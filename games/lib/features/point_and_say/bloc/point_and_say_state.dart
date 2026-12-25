import 'package:mingo_games/features/point_and_say/model/point_and_say_model.dart';
import 'package:mingo_games/utils/speech_evaluation_service.dart';

enum PointAndSayMicState { idle, listening, processing }

enum PointAndSayAnswerStatus { none, scored, error }

abstract class PointAndSayState {}

class PointAndSayLoading extends PointAndSayState {}

class PointAndSayError extends PointAndSayState {
  PointAndSayError(this.message);

  final String message;
}

class PointAndSayCompleted extends PointAndSayState {
  PointAndSayCompleted({required this.totalItems});

  final int totalItems;
}

class PointAndSayLoaded extends PointAndSayState {
  PointAndSayLoaded({
    required this.background,
    required this.items,
    required this.currentIndex,
    required this.currentItem,
    this.records = const <PointAndSayGameData>[],
    this.recordIndex = 0,
    this.isPromptVisible = false,
    this.isAnswerVisible = false,
    this.micState = PointAndSayMicState.idle,
    this.answerStatus = PointAndSayAnswerStatus.none,
    this.userAnswer = '',
    this.evaluationResult,
    this.overallScore,
    this.pronunciationScore,
    this.fluencyScore,
    this.integrityScore,
    this.rhythmScore,
    this.audioEvaluationUrl,
  });

  final String background;
  final List<PointAndSayItem> items;
  final int currentIndex;
  final PointAndSayItem currentItem;
  final List<PointAndSayGameData> records;
  final int recordIndex;
  final bool isPromptVisible;
  /// Phase 2: answer cloud (cloud-txt2) is revealed after student reads
  final bool isAnswerVisible;
  final PointAndSayMicState micState;
  final PointAndSayAnswerStatus answerStatus;
  final String userAnswer;
  final List<SpeechEvalWord>? evaluationResult;
  final double? overallScore;
  final double? pronunciationScore;
  final double? fluencyScore;
  final double? integrityScore;
  final double? rhythmScore;
  final String? audioEvaluationUrl;

  bool get isLastItem {
    final effectiveRecordsLength = records.isEmpty ? 1 : records.length;
    return recordIndex >= effectiveRecordsLength - 1 &&
        currentIndex >= items.length - 1;
  }

  PointAndSayLoaded copyWith({
    String? background,
    List<PointAndSayItem>? items,
    int? currentIndex,
    PointAndSayItem? currentItem,
    List<PointAndSayGameData>? records,
    int? recordIndex,
    bool? isPromptVisible,
    bool? isAnswerVisible,
    PointAndSayMicState? micState,
    PointAndSayAnswerStatus? answerStatus,
    String? userAnswer,
    List<SpeechEvalWord>? evaluationResult,
    double? overallScore,
    double? pronunciationScore,
    double? fluencyScore,
    double? integrityScore,
    double? rhythmScore,
    String? audioEvaluationUrl,
  }) {
    return PointAndSayLoaded(
      background: background ?? this.background,
      items: items ?? this.items,
      currentIndex: currentIndex ?? this.currentIndex,
      currentItem: currentItem ?? this.currentItem,
      records: records ?? this.records,
      recordIndex: recordIndex ?? this.recordIndex,
      isPromptVisible: isPromptVisible ?? this.isPromptVisible,
      isAnswerVisible: isAnswerVisible ?? this.isAnswerVisible,
      micState: micState ?? this.micState,
      answerStatus: answerStatus ?? this.answerStatus,
      userAnswer: userAnswer ?? this.userAnswer,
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
