import '../data/listen_the_sentence_and_tick_the_correct_picture_api.dart';
import '../model/listen_the_sentence_and_tick_the_correct_picture_model.dart';

class ListenTheSentenceAndTickTheCorrectPictureRepository {
  final ListenTheSentenceAndTickTheCorrectPictureApi _api =
      ListenTheSentenceAndTickTheCorrectPictureApi();

  Future<ListenTheSentenceAndTickTheCorrectPictureResponse> getItems({
    int startRecord = 0,
    int pageSize = 20,
  }) async {
    return _api.getItems(
      startRecord: startRecord,
      pageSize: pageSize,
    );
  }
}
