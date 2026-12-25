import 'package:mingo_games/core/services/game_api_service.dart';
import 'package:mingo_games/features/read_and_tick_or_cross/model/read_and_tick_or_cross_model.dart';

class ReadAndTickOrCrossApi {
  final GameApiService _apiService = GameApiService();

  // gameId 23 = G000022 (Read and tick or cross)
  static const int gameId = 23;

  Future<ReadAndTickOrCrossResponse> getItems({
    int startRecord = 0,
    int pageSize = 20,
  }) async {
    final response = await _apiService.fetchGameData(
      gameId: gameId,
      startRecord: startRecord,
      pageSize: pageSize,
    );
    return ReadAndTickOrCrossResponse.fromJson(response);
  }
}
