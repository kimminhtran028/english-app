abstract class FillTheBlankEvent {}

class LoadFillTheBlank extends FillTheBlankEvent {
  final Map<String, dynamic>? gameData;

  LoadFillTheBlank({this.gameData});
}

/// Submit the letters typed into the blanks, in input order.
class SubmitAnswer extends FillTheBlankEvent {
  final List<String> typed;

  SubmitAnswer(this.typed);
}

class NextQuestion extends FillTheBlankEvent {}

class RetryQuestion extends FillTheBlankEvent {}

/// Bring the mic in, once the "correct" sound has finished playing. It arrives
/// dimmed while the "tap to say the word" prompt plays.
class RevealFillTheBlankMic extends FillTheBlankEvent {}

/// Hand the mic over to the child, once the prompt has finished playing.
class EnableFillTheBlankMic extends FillTheBlankEvent {}

/// Start recording the child reading the completed word aloud.
class StartFillTheBlankListening extends FillTheBlankEvent {}

/// Stop recording and score the reading.
class StopFillTheBlankListening extends FillTheBlankEvent {}
