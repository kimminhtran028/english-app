import 'package:mingo_games/core/logging/logger_service.dart';
import 'package:mingo_games/core/services/game_api_service.dart';
import 'package:mingo_games/features/answer_the_question/model/answer_the_question_model.dart';

class AnswerTheQuestionApi {
  final GameApiService _apiService = GameApiService();

  static const int gameId = 24;

  Future<AnswerTheQuestionResponse> getItems({
    int startRecord = 0,
    int pageSize = 20,
  }) async {
    try {
      final response = await _apiService.fetchGameData(
        gameId: gameId,
        startRecord: startRecord,
        pageSize: pageSize,
      );
      return AnswerTheQuestionResponse.fromJson(response);
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in AnswerTheQuestionApi',
      );
      rethrow;
    }
  }
}
