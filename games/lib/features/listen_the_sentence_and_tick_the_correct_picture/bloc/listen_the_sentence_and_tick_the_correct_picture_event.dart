abstract class ListenTheSentenceAndTickTheCorrectPictureEvent {
  const ListenTheSentenceAndTickTheCorrectPictureEvent();
}

class LoadGame extends ListenTheSentenceAndTickTheCorrectPictureEvent {
  final Map<String, dynamic>? gameData;
  const LoadGame({this.gameData});
}

class PlayAudio extends ListenTheSentenceAndTickTheCorrectPictureEvent {
  const PlayAudio();
}

class SubmitAnswer extends ListenTheSentenceAndTickTheCorrectPictureEvent {
  final int selectedIndex;
  const SubmitAnswer(this.selectedIndex);
}

class NextQuestion extends ListenTheSentenceAndTickTheCorrectPictureEvent {
  const NextQuestion();
}

class RetryQuestion extends ListenTheSentenceAndTickTheCorrectPictureEvent {
  const RetryQuestion();
}

class CongratsOverlayComplete extends ListenTheSentenceAndTickTheCorrectPictureEvent {
  const CongratsOverlayComplete();
}
