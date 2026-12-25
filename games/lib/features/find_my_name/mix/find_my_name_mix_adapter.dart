import 'package:mingo_games/features/mix_mode/core/mix_mode_game_adapter.dart';
import 'package:mingo_games/features/find_my_name/model/find_my_name_model.dart';

class FindMyNameMixAdapter extends MixModeGameAdapter<WordQuestion> {
  FindMyNameMixAdapter({required Map<String, dynamic>? gameData})
    : super(gameData: gameData, parser: _parseQuestion);

  static WordQuestion? _parseQuestion(Map<String, dynamic> content) {
    // Try multiple field names for image
    final String? imagePath =
        content['sample'] as String? ?? content['image'] as String?;
    final String? word = content['word'] as String?;
    final List<dynamic>? options = content['options'] as List<dynamic>?;
    final int? answerIndex =
        content['answer'] is int ? content['answer'] as int : null;
    final String? transcription = content['transcription'] as String?;
    final String? audioUrl = content['audio'] as String?;

    if (imagePath == null ||
        word == null ||
        options == null ||
        answerIndex == null) {
      return null;
    }

    final List<AnswerOption> answerOptions = <AnswerOption>[];
    for (int i = 0; i < options.length; i++) {
      final dynamic opt = options[i];
      String? optText;
      String? optAudio;
      if (opt is String) {
        optText = opt;
      } else if (opt is Map<String, dynamic>) {
        optText = opt['text'] as String?;
        optAudio = opt['audio'] as String?;
      }
      if (optText == null || optText.trim().isEmpty) continue;
      answerOptions.add(AnswerOption(text: optText, isCorrect: i == answerIndex, audio: optAudio));
    }

    // Apply backend-provided shuffle order if available
    final List<dynamic>? shuffled = content['shuffled'] as List<dynamic>?;
    List<AnswerOption> displayOptions = answerOptions;
    if (shuffled != null &&
        shuffled.length == answerOptions.length &&
        shuffled.every((e) => e is int)) {
      displayOptions = shuffled
          .cast<int>()
          .where((i) => i >= 0 && i < answerOptions.length)
          .map((i) => answerOptions[i])
          .toList();
    }

    if (answerOptions.isEmpty) {
      print('[FindMyNameMixAdapter] No valid answer options created');
      return null;
    }

    final String phonetic = MixModeTextUtils.normalizePhonetic(
      transcription ?? '',
    );

    return WordQuestion(
      imagePath: imagePath,
      word: word,
      phonetic: phonetic,
      audio: audioUrl,
      answers: displayOptions,
    );
  }
}
