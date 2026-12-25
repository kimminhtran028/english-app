abstract class SayTheSentenceEvent {}

class LoadSayTheSentence extends SayTheSentenceEvent {
  final Map<String, dynamic>? gameData;

  LoadSayTheSentence({this.gameData});
}

class StartListening extends SayTheSentenceEvent {}

class StopListening extends SayTheSentenceEvent {}

class NextQuestion extends SayTheSentenceEvent {}

class RetryQuestion extends SayTheSentenceEvent {}
