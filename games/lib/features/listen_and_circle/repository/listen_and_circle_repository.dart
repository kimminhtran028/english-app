import 'package:mingo_games/features/listen_and_circle/data/listen_and_circle_api.dart';
import 'package:mingo_games/features/listen_and_circle/model/listen_and_circle_model.dart';

class ListenAndCircleRepository {
  ListenAndCircleRepository({ListenAndCircleApi? api})
    : _api = api ?? ListenAndCircleApi();

  final ListenAndCircleApi _api;

  Future<ListenAndCircleResponse> getListenAndCircleItems({
    int startRecord = 0,
    int pageSize = 20,
  }) {
    return _api.getListenAndCircleItems(
      startRecord: startRecord,
      pageSize: pageSize,
    );
  }
}
