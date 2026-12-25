import 'package:mingo_games/features/say_the_word/data/say_the_word_api.dart';
import 'package:mingo_games/features/say_the_word/model/say_the_word_model.dart';

class SayTheWordRepository {
  final SayTheWordApi _api = SayTheWordApi();

  Future<SayTheWordResponse> getSayTheWordItems({
    int startRecord = 0,
    int pageSize = 500,
  }) async {
    return await _api.getSayTheWordItems(
      startRecord: startRecord,
      pageSize: pageSize,
    );
  }
}
