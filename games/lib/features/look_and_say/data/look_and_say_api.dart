import 'package:mingo_games/core/services/game_api_service.dart';
import 'package:mingo_games/features/look_and_say/model/look_and_say_model.dart';

class LookAndSayApi {
  final GameApiService _apiService = GameApiService();

  static const int gameId = 13;

  Future<LookAndSayResponse> getLookAndSayItems({
    int startRecord = 0,
    int pageSize = 20,
  }) async {
    final response = await _apiService.fetchGameData(
      gameId: gameId,
      startRecord: startRecord,
      pageSize: pageSize,
    );

    return LookAndSayResponse.fromJson(response);
  }
}
