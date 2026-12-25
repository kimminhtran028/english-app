abstract class MatchTheShadowEvent {}

class LoadMatchTheShadow extends MatchTheShadowEvent {}

class SelectAnswer extends MatchTheShadowEvent {
  final int answerIndex;

  SelectAnswer(this.answerIndex);
}

class NextQuestion extends MatchTheShadowEvent {}

class RetryQuestion extends MatchTheShadowEvent {}

class RestartGame extends MatchTheShadowEvent {}

class SpeakWord extends MatchTheShadowEvent {}

class StopAudio extends MatchTheShadowEvent {}

class CongratsOverlayComplete extends MatchTheShadowEvent {}

class LoadMoreQuestions extends MatchTheShadowEvent {}
