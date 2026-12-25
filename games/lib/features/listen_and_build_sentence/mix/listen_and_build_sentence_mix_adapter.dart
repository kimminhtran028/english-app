import 'package:mingo_games/features/mix_mode/core/mix_mode_game_adapter.dart';
import 'package:mingo_games/features/listen_and_build_sentence/model/listen_and_build_sentence_model.dart';

class ListenAndBuildSentenceMixAdapter extends MixModeGameAdapter<ListenAndBuildSentenceItem> {
  ListenAndBuildSentenceMixAdapter({required Map<String, dynamic>? gameData})
    : super(gameData: gameData, parser: _parseListenAndBuildSentenceItem);

  static ListenAndBuildSentenceItem? _parseListenAndBuildSentenceItem(
    Map<String, dynamic> content,
  ) {
    final String? sample = content['sample'] as String?;
    final dynamic separateData = content['seperate'] ?? content['separate'];
    final String? hint = content['hint'] as String?;
    final String? audioUrl = content['audio'] as String?;

    if (sample == null || sample.isEmpty) {
      return null;
    }

    List<String> separate = [];
    if (separateData is List) {
      separate = separateData.map((e) => e.toString()).toList();
    }

    if (separate.isEmpty) {
      return null;
    }

    final Map<String, dynamic> contentMap = {
      'sample': sample,
      'seperate': separate,
      if (hint != null) 'hint': hint,
      if (audioUrl != null) 'audio': audioUrl,
    };

    return ListenAndBuildSentenceItem(
      gameItemId: 0,
      gameId: 0,
      name: sample,
      content: contentMap,
    );
  }
}




