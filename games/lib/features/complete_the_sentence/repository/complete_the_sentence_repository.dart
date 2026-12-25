import 'package:mingo_games/features/complete_the_sentence/data/complete_the_sentence_api.dart';
import 'package:mingo_games/features/complete_the_sentence/model/complete_the_sentence_model.dart';

class CompleteTheSentenceRepository {
  final CompleteTheSentenceApi _api = CompleteTheSentenceApi();

  Future<CompleteTheSentenceResponse> getCompleteTheSentenceItems({
    int startRecord = 0,
    int pageSize = 20,
  }) async {
    return await _api.getCompleteTheSentenceItems(
      startRecord: startRecord,
      pageSize: pageSize,
    );
  }
}
