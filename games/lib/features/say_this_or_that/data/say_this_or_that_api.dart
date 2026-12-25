import 'package:mingo_games/core/logging/logger_service.dart';
import 'package:mingo_games/core/services/game_api_service.dart';
import 'package:mingo_games/features/say_this_or_that/model/say_this_or_that_model.dart';

class SayThisOrThatApi {
  final GameApiService _apiService = GameApiService();

  static const int gameId = 30;

  Future<SayThisOrThatResponse> getItems({
    int startRecord = 0,
    int pageSize = 20,
  }) async {
    try {
      final response = await _apiService.fetchGameData(
        gameId: gameId,
        startRecord: startRecord,
        pageSize: pageSize,
      );
      return SayThisOrThatResponse.fromJson(response);
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in SayThisOrThatApi',
      );
      rethrow;
    }
  }
}
