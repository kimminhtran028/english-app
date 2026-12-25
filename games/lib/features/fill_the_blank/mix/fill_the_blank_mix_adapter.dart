import 'package:mingo_games/features/mix_mode/core/mix_mode_game_adapter.dart';
import '../model/fill_the_blank_model.dart';

class FillTheBlankMixAdapter extends MixModeGameAdapter<FillTheBlankItem> {
  FillTheBlankMixAdapter({required super.gameData})
      : super(parser: FillTheBlankItem.fromContent);
}
