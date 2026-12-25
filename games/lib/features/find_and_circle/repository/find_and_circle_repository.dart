import 'package:mingo_games/features/find_and_circle/data/find_and_circle_api.dart';
import 'package:mingo_games/features/find_and_circle/model/find_and_circle_model.dart';

class FindAndCircleRepository {
  FindAndCircleRepository({FindAndCircleApi? api})
    : _api = api ?? FindAndCircleApi();

  final FindAndCircleApi _api;

  Future<FindAndCircleResponse> getFindAndCircleItems({
    int startRecord = 0,
    int pageSize = 20,
  }) {
    return _api.getFindAndCircleItems(
      startRecord: startRecord,
      pageSize: pageSize,
    );
  }
}
