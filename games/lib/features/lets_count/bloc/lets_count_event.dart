abstract class LetsCountEvent {}

class LoadLetsCount extends LetsCountEvent {}

class SelectAnswer extends LetsCountEvent {
  final int answerIndex;

  SelectAnswer(this.answerIndex);
}

class CheckAnswer extends LetsCountEvent {}

class NextQuestion extends LetsCountEvent {}

class CongratsOverlayComplete extends LetsCountEvent {}

class StopAudio extends LetsCountEvent {}

class RetryQuestion extends LetsCountEvent {}

class RestartGame extends LetsCountEvent {}

class LoadMoreQuestions extends LetsCountEvent {}
