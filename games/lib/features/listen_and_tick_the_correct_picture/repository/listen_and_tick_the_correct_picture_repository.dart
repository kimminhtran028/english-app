import '../data/listen_and_tick_the_correct_picture_api.dart';
import '../model/listen_and_tick_the_correct_picture_model.dart';

class ListenAndTickTheCorrectPictureRepository {
  final ListenAndTickTheCorrectPictureApi _api =
      ListenAndTickTheCorrectPictureApi();

  Future<ListenAndTickTheCorrectPictureResponse> getItems({
    int startRecord = 0,
    int pageSize = 20,
  }) async {
    return _api.getItems(
      startRecord: startRecord,
      pageSize: pageSize,
    );
  }
}
