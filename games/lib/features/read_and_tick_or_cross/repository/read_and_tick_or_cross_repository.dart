import 'package:mingo_games/features/read_and_tick_or_cross/data/read_and_tick_or_cross_api.dart';
import 'package:mingo_games/features/read_and_tick_or_cross/model/read_and_tick_or_cross_model.dart';

class ReadAndTickOrCrossRepository {
  final ReadAndTickOrCrossApi _api = ReadAndTickOrCrossApi();

  Future<ReadAndTickOrCrossResponse> getItems({
    int startRecord = 0,
    int pageSize = 20,
  }) async {
    return await _api.getItems(
      startRecord: startRecord,
      pageSize: pageSize,
    );
  }
}
