import 'package:mingo_games/features/look_listen_write/data/look_listen_write_api.dart';
import 'package:mingo_games/features/look_listen_write/model/look_listen_write_model.dart';

class LookListenWriteRepository {
  final LookListenWriteApi _api = LookListenWriteApi();

  Future<LookListenWriteResponse> getLookListenWriteItems({
    int startRecord = 0,
    int pageSize = 20,
  }) async {
    return await _api.getLookListenWriteItems(
      startRecord: startRecord,
      pageSize: pageSize,
    );
  }
}
