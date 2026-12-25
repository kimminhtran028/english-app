import 'package:mingo_games/core/services/game_api_service.dart';
import 'package:mingo_games/features/fill_the_blank/model/fill_the_blank_model.dart';

class FillTheBlankApi {
  final GameApiService _apiService = GameApiService();

  static const int gameId = 29;

  Future<FillTheBlankResponse> getFillTheBlankItems({
    int startRecord = 0,
    int pageSize = 20,
  }) async {
    final response = await _apiService.fetchGameData(
      gameId: gameId,
      startRecord: startRecord,
      pageSize: pageSize,
    );

    return FillTheBlankResponse.fromJson(response);
  }
}
