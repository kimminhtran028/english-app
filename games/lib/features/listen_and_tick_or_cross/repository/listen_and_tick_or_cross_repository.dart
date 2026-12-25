import 'package:mingo_games/features/listen_and_tick_or_cross/data/listen_and_tick_or_cross_api.dart';
import 'package:mingo_games/features/listen_and_tick_or_cross/model/listen_and_tick_or_cross_model.dart';

class ListenAndTickOrCrossRepository {
  final ListenAndTickOrCrossApi _api = ListenAndTickOrCrossApi();

  Future<ListenAndTickOrCrossResponse> getItems({
    int startRecord = 0,
    int pageSize = 20,
  }) async {
    return await _api.getItems(
      startRecord: startRecord,
      pageSize: pageSize,
    );
  }
}
