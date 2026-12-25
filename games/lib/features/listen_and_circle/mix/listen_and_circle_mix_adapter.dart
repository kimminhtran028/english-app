import 'package:mingo_games/features/listen_and_circle/model/listen_and_circle_model.dart';
import 'package:mingo_games/features/mix_mode/core/mix_mode_game_adapter.dart';

class ListenAndCircleMixAdapter
    extends MixModeGameAdapter<ListenAndCircleItem> {
  ListenAndCircleMixAdapter({required super.gameData})
    : super(parser: _parseQuestion);

  static ListenAndCircleItem? _parseQuestion(Map<String, dynamic> content) {
    final ListenAndCircleItem item = ListenAndCircleItem.fromContent(content);
    return item.isValid ? item : null;
  }
}
