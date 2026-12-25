import 'package:mingo_games/core/services/game_api_service.dart';
import 'package:mingo_games/features/complete_the_sentence/model/complete_the_sentence_model.dart';

class CompleteTheSentenceApi {
  final GameApiService _apiService = GameApiService();

  static const int gameId = 9;

  Future<CompleteTheSentenceResponse> getCompleteTheSentenceItems({
    int startRecord = 0,
    int pageSize = 20,
  }) async {
    final response = await _apiService.fetchGameData(
      gameId: gameId,
      startRecord: startRecord,
      pageSize: pageSize,
    );

    return CompleteTheSentenceResponse.fromJson(response);
  }
}
