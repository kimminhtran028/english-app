import 'package:mingo_games/core/services/game_api_service.dart';
import 'package:mingo_games/features/listen_and_tick_or_cross/model/listen_and_tick_or_cross_model.dart';

class ListenAndTickOrCrossApi {
  final GameApiService _apiService = GameApiService();

  // gameId 16 = G000016 (Listen And Tick Or Cross)
  static const int gameId = 16;

  Future<ListenAndTickOrCrossResponse> getItems({
    int startRecord = 0,
    int pageSize = 20,
  }) async {
    final response = await _apiService.fetchGameData(
      gameId: gameId,
      startRecord: startRecord,
      pageSize: pageSize,
    );
    return ListenAndTickOrCrossResponse.fromJson(response);
  }
}
