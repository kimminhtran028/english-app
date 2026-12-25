import 'package:mingo_games/features/say_the_sentence/data/say_the_sentence_api.dart';
import 'package:mingo_games/features/say_the_sentence/model/say_the_sentence_model.dart';

class SayTheSentenceRepository {
  final SayTheSentenceApi _api = SayTheSentenceApi();

  Future<SayTheSentenceResponse> getSayTheSentenceItems({
    int startRecord = 0,
    int pageSize = 20,
  }) async {
    return await _api.getSayTheSentenceItems(
      startRecord: startRecord,
      pageSize: pageSize,
    );
  }
}
