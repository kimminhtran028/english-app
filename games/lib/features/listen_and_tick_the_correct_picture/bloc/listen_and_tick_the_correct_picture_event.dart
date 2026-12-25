abstract class ListenAndTickTheCorrectPictureEvent {
  const ListenAndTickTheCorrectPictureEvent();
}

class LoadGame extends ListenAndTickTheCorrectPictureEvent {
  final Map<String, dynamic>? gameData;
  const LoadGame({this.gameData});
}

class PlayAudio extends ListenAndTickTheCorrectPictureEvent {
  const PlayAudio();
}

class SubmitAnswer extends ListenAndTickTheCorrectPictureEvent {
  final int selectedIndex;
  const SubmitAnswer(this.selectedIndex);
}

class NextQuestion extends ListenAndTickTheCorrectPictureEvent {
  const NextQuestion();
}

class RetryQuestion extends ListenAndTickTheCorrectPictureEvent {
  const RetryQuestion();
}
