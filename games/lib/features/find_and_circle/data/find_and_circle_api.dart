import 'package:mingo_games/core/services/game_api_service.dart';
import 'package:mingo_games/features/find_and_circle/model/find_and_circle_model.dart';

class FindAndCircleApi {
  final GameApiService _apiService = GameApiService();

  static const int gameId = 26;

  Future<FindAndCircleResponse> getFindAndCircleItems({
    int startRecord = 0,
    int pageSize = 20,
  }) async {
    final response = await _apiService.fetchGameData(
      gameId: gameId,
      startRecord: startRecord,
      pageSize: pageSize,
    );
    return FindAndCircleResponse.fromJson(response);
  }
}
