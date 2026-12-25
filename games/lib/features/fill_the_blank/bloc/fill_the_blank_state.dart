import 'package:mingo_games/utils/speech_evaluation_service.dart';

import '../model/fill_the_blank_model.dart';

enum AnswerStatus { playing, correct, wrong }

enum FillTheBlankMicState { idle, listening, processing }

abstract class FillTheBlankState {}

class FillTheBlankInitial extends FillTheBlankState {}

class FillTheBlankLoading extends FillTheBlankState {}

class FillTheBlankLoaded extends FillTheBlankState {
  final List<FillTheBlankItem> items;
  final int currentItemIndex;
  final FillTheBlankItem currentItem;
  final AnswerStatus answerStatus;

  /// Tappable option letters for the current question: the answer letters plus
  /// one random distractor, shuffled.
  final List<String> choices;

  /// The letters last submitted (input order) — used to color tiles on feedback.
  final List<String> submittedLetters;
  final int correctAnswers;

  /// Bumps whenever the input tiles should reset (new question / retry).
  final int inputRevision;
  final String animationKey;

  /// Mic for reading the word aloud, offered once the answer is correct.
  final FillTheBlankMicState micState;

  /// Whether the mic has been brought on screen. Stays false while the
  /// "correct" sound plays, so the mic eases in after it rather than during.
  final bool micRevealed;

  /// True while the "tap to say the word" prompt is still playing. The mic is
  /// already on screen but stays dimmed and unresponsive until it finishes, so
  /// the child hears the instruction before they can tap.
  final bool micPrompting;

  /// True once the child has read the word and scoring finished (or failed) —
  /// the screen waits for this before celebrating and moving on.
  final bool speechDone;

  /// Scoring result for the reading. These names are read reflectively (via
  /// `dynamic`) by both `SpeechScoreScreen.fromState` and
  /// `MixModeScoreResult.fromState`, so renaming one breaks those at runtime,
  /// not at compile time. All null when the mic failed, which is how the screen
  /// tells "scored" from "couldn't score".
  final List<SpeechEvalWord>? evaluationResult;
  final double? overallScore;
  final double? pronunciationScore;
  final double? fluencyScore;
  final double? integrityScore;
  final double? rhythmScore;
  final String? audioEvaluationUrl;

  /// The word the child read aloud. Also read reflectively by
  /// `MixModeScoreResult.fromState`.
  final String userAnswer;

  bool get isLastItem => currentItemIndex >= items.length - 1;

  /// Whether the reading actually got a score back (vs. the mic failing).
  bool get hasSpeechScore => overallScore != null;

  FillTheBlankLoaded({
    required this.items,
    required this.currentItemIndex,
    required this.currentItem,
    required this.answerStatus,
    required this.choices,
    this.submittedLetters = const [],
    required this.correctAnswers,
    required this.inputRevision,
    required this.animationKey,
    this.micState = FillTheBlankMicState.idle,
    this.micRevealed = false,
    this.micPrompting = false,
    this.speechDone = false,
    this.evaluationResult,
    this.overallScore,
    this.pronunciationScore,
    this.fluencyScore,
    this.integrityScore,
    this.rhythmScore,
    this.audioEvaluationUrl,
    this.userAnswer = '',
  });

  FillTheBlankLoaded copyWith({
    List<FillTheBlankItem>? items,
    int? currentItemIndex,
    FillTheBlankItem? currentItem,
    AnswerStatus? answerStatus,
    List<String>? choices,
    List<String>? submittedLetters,
    int? correctAnswers,
    int? inputRevision,
    String? animationKey,
    FillTheBlankMicState? micState,
    bool? micRevealed,
    bool? micPrompting,
    bool? speechDone,
    SpeechEvalResult? speechResult,
    String? userAnswer,
    // Passing nulls can't clear values through `??`, so wiping the last
    // reading for a fresh question needs an explicit flag.
    bool clearSpeech = false,
  }) {
    return FillTheBlankLoaded(
      items: items ?? this.items,
      currentItemIndex: currentItemIndex ?? this.currentItemIndex,
      currentItem: currentItem ?? this.currentItem,
      answerStatus: answerStatus ?? this.answerStatus,
      choices: choices ?? this.choices,
      submittedLetters: submittedLetters ?? this.submittedLetters,
      correctAnswers: correctAnswers ?? this.correctAnswers,
      inputRevision: inputRevision ?? this.inputRevision,
      animationKey: animationKey ?? this.animationKey,
      micState: micState ?? this.micState,
      micRevealed: micRevealed ?? this.micRevealed,
      micPrompting: micPrompting ?? this.micPrompting,
      speechDone: speechDone ?? this.speechDone,
      evaluationResult:
          clearSpeech
              ? null
              : (speechResult?.detailedResult ?? evaluationResult),
      overallScore:
          clearSpeech ? null : (speechResult?.score ?? overallScore),
      pronunciationScore:
          clearSpeech
              ? null
              : (speechResult?.pronunciationScore ?? pronunciationScore),
      fluencyScore:
          clearSpeech ? null : (speechResult?.fluencyScore ?? fluencyScore),
      integrityScore:
          clearSpeech ? null : (speechResult?.integrityScore ?? integrityScore),
      rhythmScore:
          clearSpeech ? null : (speechResult?.rhythmScore ?? rhythmScore),
      audioEvaluationUrl:
          clearSpeech ? null : (speechResult?.audioUrl ?? audioEvaluationUrl),
      userAnswer: clearSpeech ? '' : (userAnswer ?? this.userAnswer),
    );
  }
}

class FillTheBlankError extends FillTheBlankState {
  final String message;

  FillTheBlankError(this.message);
}

class FillTheBlankCompleted extends FillTheBlankState {
  final int totalQuestions;
  final int correctAnswers;

  FillTheBlankCompleted({
    required this.totalQuestions,
    required this.correctAnswers,
  });
}
