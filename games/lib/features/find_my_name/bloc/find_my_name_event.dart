abstract class FindMyNameEvent {}

class LoadFindMyName extends FindMyNameEvent {}

class SelectAnswer extends FindMyNameEvent {
  final int answerIndex;

  SelectAnswer(this.answerIndex);
}

class NextQuestion extends FindMyNameEvent {}

class RetryQuestion extends FindMyNameEvent {}

class RestartGame extends FindMyNameEvent {}

class SpeakWord extends FindMyNameEvent {}

class StopAudio extends FindMyNameEvent {}

class LoadMoreQuestions extends FindMyNameEvent {}

class CongratsOverlayComplete extends FindMyNameEvent {}
