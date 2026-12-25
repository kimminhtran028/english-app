import 'package:mingo_games/core/services/game_api_service.dart';

import '../model/listen_and_tick_the_correct_picture_model.dart';

class ListenAndTickTheCorrectPictureApi {
  final GameApiService _apiService = GameApiService();

  // gameId 18 = G000017 (Listen And Tick - correct picture)
  static const int gameId = 18;

  Future<ListenAndTickTheCorrectPictureResponse> getItems({
    int startRecord = 0,
    int pageSize = 20,
  }) async {
    final response = await _apiService.fetchGameData(
      gameId: gameId,
      startRecord: startRecord,
      pageSize: pageSize,
    );
    return ListenAndTickTheCorrectPictureResponse.fromJson(response);
  }
}
