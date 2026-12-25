abstract class LookListenWriteEvent {}

class LoadLookListenWrite extends LookListenWriteEvent {
  final Map<String, dynamic>? gameData;

  LoadLookListenWrite({this.gameData});
}

class SelectChoice extends LookListenWriteEvent {
  final String letter;

  SelectChoice(this.letter);
}

class NextQuestion extends LookListenWriteEvent {}

class RetryQuestion extends LookListenWriteEvent {}

class SpeakWord extends LookListenWriteEvent {}
