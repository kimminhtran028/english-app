import 'package:mingo_games/core/logging/logger_service.dart';
import 'package:mingo_games/features/look_listen_and_trace/data/look_listen_and_trace_api_service.dart';
import 'package:mingo_games/features/look_listen_and_trace/model/look_listen_and_trace_item.dart';

class LookListenAndTraceRepository {
  final LookListenAndTraceApiService _apiService =
      LookListenAndTraceApiService();

  Future<List<LookListenAndTraceItem>> getItems({
    int startRecord = 0,
    int pageSize = 40,
  }) async {
    try {
      final response = await _apiService.fetchGameItems(
        startRecord: startRecord,
        pageSize: pageSize,
      );
      return response.items;
    } catch (e, stack) {
      LoggerService.instance.logError(e, stack, reason: 'Error in LookListenAndTraceRepository');
      return <LookListenAndTraceItem>[];
    }
  }
}
