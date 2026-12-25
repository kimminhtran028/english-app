import 'package:mingo_games/features/fill_the_blank/data/fill_the_blank_api.dart';
import 'package:mingo_games/features/fill_the_blank/model/fill_the_blank_model.dart';

class FillTheBlankRepository {
  final FillTheBlankApi _api = FillTheBlankApi();

  Future<FillTheBlankResponse> getFillTheBlankItems({
    int startRecord = 0,
    int pageSize = 20,
  }) async {
    return await _api.getFillTheBlankItems(
      startRecord: startRecord,
      pageSize: pageSize,
    );
  }
}
