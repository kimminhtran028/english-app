abstract class AnswerTheQuestionEvent {}

class LoadAnswerTheQuestion extends AnswerTheQuestionEvent {
  final Map<String, dynamic>? gameData;

  LoadAnswerTheQuestion({this.gameData});
}

class PlayQuestionAudioATQ extends AnswerTheQuestionEvent {}

class StopQuestionAudioATQ extends AnswerTheQuestionEvent {}

class StartListeningATQ extends AnswerTheQuestionEvent {}

class StopListeningATQ extends AnswerTheQuestionEvent {}

class NextQuestionATQ extends AnswerTheQuestionEvent {}

class RetryQuestionATQ extends AnswerTheQuestionEvent {}
