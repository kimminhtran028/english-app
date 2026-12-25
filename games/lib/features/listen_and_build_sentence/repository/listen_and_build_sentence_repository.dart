import 'package:mingo_games/core/services/game_api_service.dart';
import 'package:mingo_games/features/listen_and_build_sentence/model/listen_and_build_sentence_model.dart';
import 'package:mingo_games/core/logging/logger_service.dart';

class ListenAndBuildSentenceRepository {
  final GameApiService _apiService = GameApiService();

  // gameId 20 = G000019 (Listen And Build A Sentence)
  static const int gameId = 20;

  /// Fetch listen and build sentence game items from API
  Future<List<ListenAndBuildSentenceItem>> getListenAndBuildSentenceItems({
    int startRecord = 0,
    int pageSize = 40,
  }) async {
    try {
      final raw = await _apiService.fetchGameData(
        gameId: gameId,
        startRecord: startRecord,
        pageSize: pageSize,
      );

      final response = ListenAndBuildSentenceResponse.fromJson(raw);

      return response.items;
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in listen_and_build_sentence_repository',
      ); // Return empty list on error
      return [];
    }
  }
}
