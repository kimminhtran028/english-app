import 'package:mingo_games/features/mix_mode/core/mix_mode_game_adapter.dart';
import 'package:mingo_games/features/wordgame/model/wordgame_model.dart';

class WordGameMixAdapter extends MixModeGameAdapter<WordGameItem> {
  WordGameMixAdapter({required Map<String, dynamic>? gameData})
    : super(gameData: gameData, parser: _parseWordGameItem);

  static WordGameItem? _parseWordGameItem(Map<String, dynamic> content) {
    final String? word = content['word'] as String?;
    final String? transcription = content['transcription'] as String?;
    final String? sample = content['sample'] as String?;
    final String? audioUrl = content['audio'] as String?;
    final String? hint = content['hint'] as String?;

    if (word == null || word.isEmpty) {
      return null;
    }

    final String phonetic = MixModeTextUtils.normalizePhonetic(
      transcription ?? '',
    );

    final Map<String, dynamic> contentMap = {
      'word': word,
      'transcription': phonetic,
      if (sample != null) 'sample': sample,
      if (audioUrl != null) 'audio': audioUrl,
      if (hint != null) 'hint': hint,
    };

    return WordGameItem(
      gameItemId: 0,
      gameId: 0,
      name: word,
      content: contentMap,
    );
  }
}
