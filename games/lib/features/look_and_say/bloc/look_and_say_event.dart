abstract class LookAndSayEvent {}

class LoadLookAndSay extends LookAndSayEvent {
  final Map<String, dynamic>? gameData;

  LoadLookAndSay({this.gameData});
}

class StartListening extends LookAndSayEvent {}

class StopListening extends LookAndSayEvent {}

class UpdateAnswer extends LookAndSayEvent {
  final String answer;

  UpdateAnswer(this.answer);
}

class CheckAnswer extends LookAndSayEvent {}

class NextQuestion extends LookAndSayEvent {}

class RetryQuestion extends LookAndSayEvent {}
