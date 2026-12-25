abstract class SpotTheDifferenceEvent {}

class LoadSpotTheDifference extends SpotTheDifferenceEvent {}

class SelectAnswer extends SpotTheDifferenceEvent {
  final int answerIndex;

  SelectAnswer(this.answerIndex);
}

class NextQuestion extends SpotTheDifferenceEvent {}

class RetryQuestion extends SpotTheDifferenceEvent {}

class RestartGame extends SpotTheDifferenceEvent {}

class SpeakWord extends SpotTheDifferenceEvent {}

class StopAudio extends SpotTheDifferenceEvent {}

class LoadMoreQuestions extends SpotTheDifferenceEvent {}

class CongratsOverlayComplete extends SpotTheDifferenceEvent {}
