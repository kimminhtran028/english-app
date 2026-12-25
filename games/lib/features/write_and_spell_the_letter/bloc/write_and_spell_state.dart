import 'package:mingo_games/features/write_and_spell_the_letter/model/write_and_spell_item.dart';
import 'package:mingo_games/utils/speech_evaluation_service.dart';

enum GamePhase { tracing, saying }

enum MicState { idle, listening, processing }

enum SpeechResult { none, correct, incorrect }

// ─────────────────────────────────────────────────────────────────────────────

abstract class WriteAndSpellState {}

class WriteAndSpellLoading extends WriteAndSpellState {}

class WriteAndSpellError extends WriteAndSpellState {
  final String message;
  WriteAndSpellError(this.message);
}

class WriteAndSpellCompleted extends WriteAndSpellState {
  final int totalItems;
  WriteAndSpellCompleted({required this.totalItems});
}

class WriteAndSpellLoaded extends WriteAndSpellState {
  WriteAndSpellLoaded({
    required this.items,
    required this.currentIndex,
    required this.phase,
    this.micState = MicState.idle,
    this.speechResult = SpeechResult.none,
    this.evaluationResult,
    this.overallScore,
    this.pronunciationScore,
    this.fluencyScore,
    this.integrityScore,
    this.rhythmScore,
    this.audioEvaluationUrl,
    this.animationKey = '',
    this.isMixMode = false,
  });

  final List<WriteAndSpellItem> items;
  final int currentIndex;
  final GamePhase phase;
  final MicState micState;
  final SpeechResult speechResult;

  // Speech scoring (mirrors SayTheSentence)
  final List<SpeechEvalWord>? evaluationResult;
  final double? overallScore;
  final double? pronunciationScore;
  final double? fluencyScore;
  final double? integrityScore;
  final double? rhythmScore;
  final String? audioEvaluationUrl;

  final String animationKey;
  final bool isMixMode;

  WriteAndSpellItem get currentItem => items[currentIndex];

  WriteAndSpellLoaded copyWith({
    List<WriteAndSpellItem>? items,
    int? currentIndex,
    GamePhase? phase,
    MicState? micState,
    SpeechResult? speechResult,
    List<SpeechEvalWord>? evaluationResult,
    double? overallScore,
    double? pronunciationScore,
    double? fluencyScore,
    double? integrityScore,
    double? rhythmScore,
    String? audioEvaluationUrl,
    String? animationKey,
    bool? isMixMode,
  }) {
    return WriteAndSpellLoaded(
      items: items ?? this.items,
      currentIndex: currentIndex ?? this.currentIndex,
      phase: phase ?? this.phase,
      micState: micState ?? this.micState,
      speechResult: speechResult ?? this.speechResult,
      evaluationResult: evaluationResult ?? this.evaluationResult,
      overallScore: overallScore ?? this.overallScore,
      pronunciationScore: pronunciationScore ?? this.pronunciationScore,
      fluencyScore: fluencyScore ?? this.fluencyScore,
      integrityScore: integrityScore ?? this.integrityScore,
      rhythmScore: rhythmScore ?? this.rhythmScore,
      audioEvaluationUrl: audioEvaluationUrl ?? this.audioEvaluationUrl,
      animationKey: animationKey ?? this.animationKey,
      isMixMode: isMixMode ?? this.isMixMode,
    );
  }
}
