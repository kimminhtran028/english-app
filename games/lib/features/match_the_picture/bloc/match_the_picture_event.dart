abstract class MatchThePictureEvent {}

class LoadMatchThePicture extends MatchThePictureEvent {}

class SelectAnswer extends MatchThePictureEvent {
  final int answerIndex;

  SelectAnswer(this.answerIndex);
}

class NextQuestion extends MatchThePictureEvent {}

class RetryQuestion extends MatchThePictureEvent {}

class RestartGame extends MatchThePictureEvent {}

class SpeakWord extends MatchThePictureEvent {}

class StopAudio extends MatchThePictureEvent {}

class CongratsOverlayComplete extends MatchThePictureEvent {}

class LoadMoreQuestions extends MatchThePictureEvent {}
