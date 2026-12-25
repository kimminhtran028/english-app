import 'package:mingo_games/features/point_and_say/data/point_and_say_api.dart';
import 'package:mingo_games/features/point_and_say/model/point_and_say_model.dart';

class PointAndSayRepository {
  PointAndSayRepository({PointAndSayApi? api})
    : _api = api ?? PointAndSayApi();

  final PointAndSayApi _api;

  Future<PointAndSayResponse> getPointAndSayItems({
    int startRecord = 0,
    int pageSize = 20,
  }) {
    return _api.getPointAndSayItems(
      startRecord: startRecord,
      pageSize: pageSize,
    );
  }
}
