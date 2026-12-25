import 'package:mingo_games/features/look_and_say/data/look_and_say_api.dart';
import 'package:mingo_games/features/look_and_say/model/look_and_say_model.dart';

class LookAndSayRepository {
  final LookAndSayApi _api = LookAndSayApi();

  Future<LookAndSayResponse> getLookAndSayItems({
    int startRecord = 0,
    int pageSize = 20,
  }) async {
    return await _api.getLookAndSayItems(
      startRecord: startRecord,
      pageSize: pageSize,
    );
  }
}
