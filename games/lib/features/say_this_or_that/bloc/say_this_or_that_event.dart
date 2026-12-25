abstract class SayThisOrThatEvent {}

class LoadSayThisOrThat extends SayThisOrThatEvent {
  final Map<String, dynamic>? gameData;

  LoadSayThisOrThat({this.gameData});
}

class StartListeningSTT extends SayThisOrThatEvent {}

class StopListeningSTT extends SayThisOrThatEvent {}

class NextQuestionSTT extends SayThisOrThatEvent {}

class RetryQuestionSTT extends SayThisOrThatEvent {}
