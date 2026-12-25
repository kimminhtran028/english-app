abstract class ListenAndTickOrCrossEvent {}

class LoadGame extends ListenAndTickOrCrossEvent {}

class PlayAudio extends ListenAndTickOrCrossEvent {}

class SubmitAnswer extends ListenAndTickOrCrossEvent {
  final bool userAnswer;
  SubmitAnswer(this.userAnswer);
}

class NextQuestion extends ListenAndTickOrCrossEvent {}

class RetryQuestion extends ListenAndTickOrCrossEvent {}
