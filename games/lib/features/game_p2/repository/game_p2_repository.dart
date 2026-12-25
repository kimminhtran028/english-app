import 'package:mingo_games/features/game_p2/data/game_p2_api.dart';
import 'package:mingo_games/features/game_p2/model/game_p2_model.dart';

class GameP2Repository {
  final GameP2Api _api = GameP2Api();

  Future<GameP2Response> getGameP2Items({
    int startRecord = 0,
    int pageSize = 500,
  }) async {
    return await _api.getGameP2Items(
      startRecord: startRecord,
      pageSize: pageSize,
    );
  }
}
