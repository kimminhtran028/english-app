abstract class CompleteTheSentenceEvent {}

class LoadCompleteTheSentence extends CompleteTheSentenceEvent {
  final Map<String, dynamic>? gameData;

  LoadCompleteTheSentence({this.gameData});
}

class StartListening extends CompleteTheSentenceEvent {}

class StopListening extends CompleteTheSentenceEvent {}

class NextQuestion extends CompleteTheSentenceEvent {}

class RetryQuestion extends CompleteTheSentenceEvent {}
