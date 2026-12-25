import 'package:mingo_games/utils/speech_evaluation_service.dart';

class MixModeScoreResult {
  const MixModeScoreResult({
    required this.score,
    this.userAnswer,
    this.speechData,
    this.isCorrect = true,
  });

  factory MixModeScoreResult.fromState({
    required String target,
    required dynamic state,
    String type = 'speech',
  }) {
    return MixModeScoreResult.fromSpeech(
      target: target,
      userAnswer: state.userAnswer,
      overallScore: state.overallScore,
      pronunciationScore: state.pronunciationScore,
      fluencyScore: state.fluencyScore,
      integrityScore: state.integrityScore,
      rhythmScore: state.rhythmScore,
      audioUrl: state.audioEvaluationUrl,
      detailedResult: state.evaluationResult,
      type: type,
    );
  }

  factory MixModeScoreResult.fromSpeech({
    required String target,
    required String? userAnswer,
    required double? overallScore,
    double? pronunciationScore,
    double? fluencyScore,
    double? integrityScore,
    double? rhythmScore,
    String? audioUrl,
    List<SpeechEvalWord>? detailedResult,
    String type = 'speech',
  }) {
    final int finalScore = normalizeScore(overallScore);
    return MixModeScoreResult(
      score: finalScore,
      userAnswer: userAnswer,
      speechData: <String, dynamic>{
        'type': type,
        'target': target,
        'userAnswer': userAnswer,
        'finalScore': finalScore,
        'overallScore': overallScore,
        'pronunciationScore': pronunciationScore,
        'fluencyScore': fluencyScore,
        'integrityScore': integrityScore,
        'rhythmScore': rhythmScore,
        'audioUrl': audioUrl,
        'detailedResult': detailedResult?.map(_wordToJson).toList(),
      },
      isCorrect: true,
    );
  }

  final int score;
  final String? userAnswer;
  final Object? speechData;
  final bool isCorrect;

  static int normalizeScore(double? score) {
    if (score == null || score.isNaN || score.isInfinite) {
      return 0;
    }
    final double normalized = score > 10 ? score / 10 : score;
    return normalized.round().clamp(0, 10);
  }

  static MixModeScoreResult averageSpeechAttempts(
    List<MixModeScoreResult> attempts, {
    String type = 'speech',
  }) {
    if (attempts.isEmpty) {
      return const MixModeScoreResult(score: 10, isCorrect: true);
    }

    final int finalScore = (attempts.fold<int>(
              0,
              (sum, item) => sum + item.score,
            ) /
            attempts.length)
        .round()
        .clamp(0, 10);

    return MixModeScoreResult(
      score: finalScore,
      userAnswer: attempts
          .map((item) => item.userAnswer)
          .whereType<String>()
          .where((item) => item.isNotEmpty)
          .join('|'),
      speechData: <String, dynamic>{
        'type': type,
        'attempts':
            attempts
                .asMap()
                .entries
                .map(
                  (entry) => <String, dynamic>{
                    'index': entry.key + 1,
                    'score': entry.value.score,
                    'userAnswer': entry.value.userAnswer,
                    'speechData': entry.value.speechData,
                  },
                )
                .toList(),
        'finalScore': finalScore,
      },
      isCorrect: true,
    );
  }
}

Map<String, dynamic> _wordToJson(SpeechEvalWord word) {
  return <String, dynamic>{
    'word': word.word,
    'score': word.score,
    'phonemes':
        word.phonemes
            .map(
              (phoneme) => <String, dynamic>{
                'phoneme': phoneme.phoneme,
                'score': phoneme.score,
                'color': phoneme.color,
              },
            )
            .toList(),
  };
}
