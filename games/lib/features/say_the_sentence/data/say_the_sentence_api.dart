import 'package:mingo_games/core/services/game_api_service.dart';
import 'package:mingo_games/features/say_the_sentence/model/say_the_sentence_model.dart';

class SayTheSentenceApi {
  final GameApiService _apiService = GameApiService();

  // gameId 15 = G000015 (Say The Sentence)
  static const int gameId = 15;

  Future<SayTheSentenceResponse> getSayTheSentenceItems({
    int startRecord = 0,
    int pageSize = 20,
  }) async {
    final response = await _apiService.fetchGameData(
      gameId: gameId,
      startRecord: startRecord,
      pageSize: pageSize,
    );
    return SayTheSentenceResponse.fromJson(response);
  }
}
