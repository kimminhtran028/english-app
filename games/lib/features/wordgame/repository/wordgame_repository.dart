import 'package:mingo_games/core/services/game_api_service.dart';
import 'package:mingo_games/features/wordgame/model/wordgame_model.dart';
import 'package:mingo_games/core/logging/logger_service.dart';

class WordgameRepository {
  final GameApiService _apiService = GameApiService();
  static const int gameId = 1;

  /// Fetch word game items from API
  Future<List<WordGameItem>> getWordGameItems({
    int startRecord = 0,
    int pageSize = 40,
  }) async {
    try {
      final raw = await _apiService.fetchGameData(
        gameId: gameId,
        startRecord: startRecord,
        pageSize: pageSize,
      );

      final response = WordGameResponse.fromJson(raw);

      return response.items;
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in wordgame_repository',
      ); // Return empty list on error
      return [];
    }
  }
}
