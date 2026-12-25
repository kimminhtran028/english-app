import 'package:mingo_games/features/mix_mode/core/mix_mode_game_adapter.dart';
import 'package:mingo_games/features/match_the_shadow/model/match_the_shadow_model.dart';

class MatchTheShadowMixAdapter extends MixModeGameAdapter<WordQuestion> {
  MatchTheShadowMixAdapter({required Map<String, dynamic>? gameData})
    : super(gameData: gameData, parser: _parseQuestion);

  static WordQuestion? _parseQuestion(Map<String, dynamic> content) {
    final String? sample = content['sample'] as String?;
    final String? word = content['word'] as String?;
    final List<dynamic>? rawOptions = content['options'] as List<dynamic>?;
    final int? answerIndex =
        content['answer'] is int ? content['answer'] as int : null;
    final String? transcription = content['transcription'] as String?;
    final List<dynamic>? shuffled = content['shuffled'] as List<dynamic>?;

    if (sample == null ||
        word == null ||
        rawOptions == null ||
        answerIndex == null) {
      return null;
    }

    // Extract indexed options with image and audio
    final List<_IndexedOption> extractedOptions = [];
    for (int i = 0; i < rawOptions.length; i++) {
      final dynamic opt = rawOptions[i];
      String? imagePath;
      String? optAudio;
      if (opt is Map) {
        imagePath = opt['image'] as String?;
        optAudio = opt['audio'] as String?;
      } else if (opt is String) {
        imagePath = opt;
      }
      if (imagePath == null || imagePath.trim().isEmpty) continue;
      extractedOptions.add(_IndexedOption(index: i, url: imagePath, audio: optAudio));
    }

    if (extractedOptions.isEmpty) return null;

    final String? audioUrl = content['audio'] as String?;

    // Apply shuffle order if provided
    final List<int> shuffleOrder = _extractShuffleOrder(shuffled, extractedOptions.length);
    final List<_IndexedOption> orderedOptions = shuffleOrder.isEmpty
        ? extractedOptions
        : shuffleOrder
            .where((idx) => idx >= 0 && idx < extractedOptions.length)
            .map((idx) => extractedOptions[idx])
            .toList();

    final int correctDisplayIndex = shuffleOrder.isEmpty
        ? answerIndex
        : shuffleOrder.indexOf(answerIndex);

    if (correctDisplayIndex == -1 || correctDisplayIndex >= orderedOptions.length) {
      return null;
    }

    final List<AnswerOption> answerOptions = [
      for (int i = 0; i < orderedOptions.length; i++)
        AnswerOption(
          imagePath: orderedOptions[i].url,
          isCorrect: i == correctDisplayIndex,
          audio: orderedOptions[i].audio,
        ),
    ];

    final String phonetic = MixModeTextUtils.normalizePhonetic(transcription ?? '');

    return WordQuestion(
      questionImagePath: sample,
      word: word,
      phonetic: phonetic,
      audio: audioUrl,
      answers: answerOptions,
    );
  }

  static List<int> _extractShuffleOrder(dynamic shuffled, int length) {
    if (shuffled is! List) return const [];
    final List<int> indices = [];
    for (final dynamic value in shuffled) {
      if (value is int) indices.add(value);
    }
    if (indices.length != length) return const [];
    return indices;
  }
}

class _IndexedOption {
  _IndexedOption({required this.index, required this.url, this.audio});
  final int index;
  final String url;
  final String? audio;
}
