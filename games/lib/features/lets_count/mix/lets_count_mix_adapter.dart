import 'package:mingo_games/features/mix_mode/core/mix_mode_game_adapter.dart';
import 'package:mingo_games/features/lets_count/model/lets_count_model.dart';

class LetsCountMixAdapter extends MixModeGameAdapter<CountQuestion> {
  LetsCountMixAdapter({required Map<String, dynamic>? gameData})
    : super(gameData: gameData, parser: _parseQuestion);

  static CountQuestion? _parseQuestion(Map<String, dynamic> content) {
    // Try both 'image' and 'sample' fields
    final String? imagePath =
        content['image'] as String? ?? content['sample'] as String?;

    final List<dynamic>? options = content['options'] as List<dynamic>?;
    final int? answerIndex =
        content['answer'] is int ? content['answer'] as int : null;
    final String? audioUrl = content['audio'] as String?;

    if (imagePath == null || options == null || answerIndex == null) {
      return null;
    }

    final List<AnswerOption> answerOptions = <AnswerOption>[];
    for (int i = 0; i < options.length; i++) {
      final dynamic opt = options[i];
      int? number;
      String? optAudioUrl;

      if (opt is Map<String, dynamic>) {
        final text = opt['text'];
        if (text is int) {
          number = text;
        } else if (text is num) {
          number = text.toInt();
        } else if (text is String) {
          number = int.tryParse(text);
        }
        final audio = opt['audio'];
        if (audio is String && audio.trim().isNotEmpty) {
          optAudioUrl = audio.trim();
        }
      } else if (opt is int) {
        number = opt;
      } else if (opt is String) {
        number = int.tryParse(opt);
      }

      if (number == null) continue;
      answerOptions.add(
        AnswerOption(number: number, isCorrect: i == answerIndex, audioUrl: optAudioUrl),
      );
    }

    int? itemCount;
    if (answerIndex < answerOptions.length) {
      itemCount = answerOptions
          .firstWhere((a) => a.isCorrect, orElse: () => answerOptions.first)
          .number;
    }

    if (answerOptions.isEmpty || itemCount == null) {
      return null;
    }

    return CountQuestion(
      questionImagePath: imagePath,
      itemCount: itemCount,
      answers: answerOptions,
      audioUrl: audioUrl,
    );
  }
}
