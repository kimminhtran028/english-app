import 'package:mingo_games/core/logging/logger_service.dart';
import 'package:mingo_games/core/services/game_api_service.dart';
import 'package:mingo_games/features/spin_the_wheel/model/spin_the_wheel_response.dart';

/// Fetches the Spin the Wheel container data (gameId 25) from the backend,
/// following the same `GameApiService.fetchGameData` pattern as the other
/// games. No mock fallback: on error/empty the wheel simply shows nothing.
class SpinTheWheelApi {
  final GameApiService _apiService = GameApiService();

  static const int gameId = 25;

  Future<SpinTheWheelResponse> getItems({
    int startRecord = 0,
    int pageSize = 100,
  }) async {
    try {
      final response = await _apiService.fetchGameData(
        gameId: gameId,
        startRecord: startRecord,
        pageSize: pageSize,
      );
      return SpinTheWheelResponse.fromJson(response);
    } catch (e, stack) {
      LoggerService.instance
          .logError(e, stack, reason: 'Error in SpinTheWheelApi');
      return const SpinTheWheelResponse(
        pageIndex: 1,
        pageSize: 0,
        total: 0,
        items: [],
      );
    }
  }
}
