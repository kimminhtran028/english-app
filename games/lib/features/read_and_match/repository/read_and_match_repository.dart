import 'package:mingo_games/features/read_and_match/data/read_and_match_api.dart';
import 'package:mingo_games/features/read_and_match/model/read_and_match_model.dart';

class ReadAndMatchRepository {
  final ReadAndMatchApi _api = ReadAndMatchApi();

  Future<ReadAndMatchResponse> getReadAndMatchItems({
    int startRecord = 0,
    int pageSize = 20,
  }) async {
    return await _api.getReadAndMatchItems(
      startRecord: startRecord,
      pageSize: pageSize,
    );
  }
}
