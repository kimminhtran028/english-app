import 'package:mingo_games/core/services/game_api_service.dart';
import 'package:mingo_games/features/look_listen_and_trace/model/look_listen_and_trace_item.dart';

/// API service for Look, Listen and Trace game
class LookListenAndTraceApiService {
  final GameApiService _apiService = GameApiService();
  // gameId 21 = G000020 (Look, Listen And Trace)
  static const int gameId = 21;

  Future<LookListenAndTraceResponse> fetchGameItems({
    int startRecord = 0,
    int pageSize = 40,
  }) async {
    final raw = await _apiService.fetchGameData(
      gameId: gameId,
      startRecord: startRecord,
      pageSize: pageSize,
    );
    return LookListenAndTraceResponse.fromJson(raw);
  }
}
