import 'package:mingo_games/core/services/game_api_service.dart';
import 'package:mingo_games/features/look_listen_write/model/look_listen_write_model.dart';

class LookListenWriteApi {
  final GameApiService _apiService = GameApiService();

  static const int gameId = 10;

  Future<LookListenWriteResponse> getLookListenWriteItems({
    int startRecord = 0,
    int pageSize = 20,
  }) async {
    final response = await _apiService.fetchGameData(
      gameId: gameId,
      startRecord: startRecord,
      pageSize: pageSize,
    );

    return LookListenWriteResponse.fromJson(response);
  }
}
