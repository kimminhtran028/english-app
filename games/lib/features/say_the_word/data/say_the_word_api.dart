import 'package:mingo_games/core/services/game_api_service.dart';
import 'package:mingo_games/features/say_the_word/model/say_the_word_model.dart';

class SayTheWordApi {
  final GameApiService _apiService = GameApiService();

  static const int gameId = 12;

  Future<SayTheWordResponse> getSayTheWordItems({
    int startRecord = 0,
    int pageSize = 500,
  }) async {
    final response = await _apiService.fetchGameData(
      gameId: gameId,
      startRecord: startRecord,
      pageSize: pageSize,
    );

    return SayTheWordResponse.fromJson(response);
  }
}
