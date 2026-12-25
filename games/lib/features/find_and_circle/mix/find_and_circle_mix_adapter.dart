import 'package:mingo_games/features/find_and_circle/model/find_and_circle_model.dart';
import 'package:mingo_games/features/mix_mode/core/mix_mode_game_adapter.dart';

class FindAndCircleMixAdapter extends MixModeGameAdapter<FindAndCircleItem> {
  FindAndCircleMixAdapter({required super.gameData})
    : super(parser: _parseQuestion);

  static FindAndCircleItem? _parseQuestion(Map<String, dynamic> content) {
    final FindAndCircleItem item = FindAndCircleItem.fromContent(content);
    return item.isValid ? item : null;
  }
}
