import 'package:mingo_games/core/services/game_api_service.dart';
import 'package:mingo_games/features/translateGame/model/translateGame_model.dart';
import 'package:mingo_games/core/logging/logger_service.dart';

class TranslateGameRepository {
  final GameApiService _apiService = GameApiService();
  static const int gameId = 4;

  /// Fetch translate game items from API
  Future<List<TranslateGameItem>> getTranslateGameItems({
    int startRecord = 0,
    int pageSize = 40,
  }) async {
    try {
      final raw = await _apiService.fetchGameData(
        gameId: gameId,
        startRecord: startRecord,
        pageSize: pageSize,
      );

      final response = TranslateGameResponse.fromJson(raw);

      return response.items;
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in translateGame_repository',
      ); // Return empty list on error
      return [];
    }
  }
}
