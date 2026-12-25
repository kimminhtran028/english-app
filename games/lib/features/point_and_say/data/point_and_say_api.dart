import 'package:mingo_games/core/services/game_api_service.dart';
import 'package:mingo_games/features/point_and_say/model/point_and_say_model.dart';

class PointAndSayApi {
  final GameApiService _apiService = GameApiService();

  static const int gameId = 28;

  Future<PointAndSayResponse> getPointAndSayItems({
    int startRecord = 0,
    int pageSize = 20,
  }) async {
    final response = await _apiService.fetchGameData(
      gameId: gameId,
      startRecord: startRecord,
      pageSize: pageSize,
    );
    return PointAndSayResponse.fromJson(response);
  }
}
