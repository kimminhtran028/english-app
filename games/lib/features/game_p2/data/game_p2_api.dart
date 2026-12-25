import 'package:mingo_games/core/services/game_api_service.dart';
import 'package:mingo_games/features/game_p2/model/game_p2_model.dart';

class GameP2Api {
  final GameApiService _apiService = GameApiService();

  // gameId 22 = G000021 (Listen and repeat - mystery box)
  static const int gameId = 22;

  Future<GameP2Response> getGameP2Items({
    int startRecord = 0,
    int pageSize = 500,
  }) async {
    final response = await _apiService.fetchGameData(
      gameId: gameId,
      startRecord: startRecord,
      pageSize: pageSize,
    );

    return GameP2Response.fromJson(response);
  }
}
