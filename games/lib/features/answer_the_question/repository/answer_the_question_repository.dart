import 'package:mingo_games/features/answer_the_question/data/answer_the_question_api.dart';
import 'package:mingo_games/features/answer_the_question/model/answer_the_question_model.dart';

class AnswerTheQuestionRepository {
  final AnswerTheQuestionApi _api = AnswerTheQuestionApi();

  Future<AnswerTheQuestionResponse> getItems() async {
    return _api.getItems();
  }
}
