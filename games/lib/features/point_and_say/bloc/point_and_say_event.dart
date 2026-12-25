abstract class PointAndSayEvent {}

class LoadPointAndSay extends PointAndSayEvent {
  LoadPointAndSay({this.gameData});

  final Map<String, dynamic>? gameData;
}

class OpenPointPrompt extends PointAndSayEvent {}

/// Reveals the answer cloud (cloud-txt2) after the student has read the question
class RevealPointAndSayAnswer extends PointAndSayEvent {}

class StartPointAndSayListening extends PointAndSayEvent {}

class StopPointAndSayListening extends PointAndSayEvent {}

class NextPointAndSayItem extends PointAndSayEvent {}

class RetryPointAndSayItem extends PointAndSayEvent {}
