import 'package:mingo_games/core/services/game_api_service.dart';
import 'package:mingo_games/features/listen_and_repeat/model/listen_and_repeat_item.dart';
import 'package:mingo_games/core/logging/logger_service.dart';

class ListenAndRepeatRepository {
  final GameApiService _apiService = GameApiService();
  static const int gameId = 11; // Listen and Repeat game ID

  /// Fetch listen and repeat items from API
  Future<List<ListenAndRepeatItem>> getListenAndRepeatItems({
    int startRecord = 0,
    int pageSize = 40,
  }) async {
    try {
      final raw = await _apiService.fetchGameData(
        gameId: gameId,
        startRecord: startRecord,
        pageSize: pageSize,
      );

      final response = ListenAndRepeatResponse.fromJson(raw);

      return response.items;
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in listen_and_repeat_repository',
      ); // Return empty list on error
      return [];
    }
  }
}
