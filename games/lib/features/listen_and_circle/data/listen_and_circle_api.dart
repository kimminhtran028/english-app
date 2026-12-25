import 'package:mingo_games/core/services/game_api_service.dart';
import 'package:mingo_games/features/listen_and_circle/model/listen_and_circle_model.dart';

class ListenAndCircleApi {
  final GameApiService _apiService = GameApiService();

  static const int gameId = 27;

  Future<ListenAndCircleResponse> getListenAndCircleItems({
    int startRecord = 0,
    int pageSize = 20,
  }) async {
    final response = await _apiService.fetchGameData(
      gameId: gameId,
      startRecord: startRecord,
      pageSize: pageSize,
    );
    return ListenAndCircleResponse.fromJson(response);
  }
}
