import 'package:mingo_games/core/services/game_api_service.dart';

import '../model/listen_the_sentence_and_tick_the_correct_picture_model.dart';

class ListenTheSentenceAndTickTheCorrectPictureApi {
  final GameApiService _apiService = GameApiService();

  // gameId 19 = G000018 (Listen And Tick - sentence version)
  static const int gameId = 19;

  Future<ListenTheSentenceAndTickTheCorrectPictureResponse> getItems({
    int startRecord = 0,
    int pageSize = 20,
  }) async {
    final response = await _apiService.fetchGameData(
      gameId: gameId,
      startRecord: startRecord,
      pageSize: pageSize,
    );
    return ListenTheSentenceAndTickTheCorrectPictureResponse.fromJson(response);
  }
}
