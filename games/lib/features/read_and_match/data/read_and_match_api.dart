import 'package:mingo_games/core/services/game_api_service.dart';
import 'package:mingo_games/features/read_and_match/model/read_and_match_model.dart';

class ReadAndMatchApi {
  final GameApiService _apiService = GameApiService();

  static const int gameId = 14;

  Future<ReadAndMatchResponse> getReadAndMatchItems({
    int startRecord = 0,
    int pageSize = 20,
  }) async {
    final response = await _apiService.fetchGameData(
      gameId: gameId,
      startRecord: startRecord,
      pageSize: pageSize,
    );

    return ReadAndMatchResponse.fromJson(response);
  }
}
