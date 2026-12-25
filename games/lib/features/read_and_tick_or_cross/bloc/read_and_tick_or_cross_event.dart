abstract class ReadAndTickOrCrossEvent {}

class LoadGame extends ReadAndTickOrCrossEvent {}

class SubmitAnswer extends ReadAndTickOrCrossEvent {
  final bool userAnswer;
  SubmitAnswer(this.userAnswer);
}

class NextQuestion extends ReadAndTickOrCrossEvent {}

class RetryQuestion extends ReadAndTickOrCrossEvent {}
