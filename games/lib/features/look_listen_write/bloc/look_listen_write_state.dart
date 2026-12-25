import '../model/look_listen_write_model.dart';

enum AnswerStatus { playing, correct, wrong }

abstract class LookListenWriteState {}

class LookListenWriteInitial extends LookListenWriteState {}

class LookListenWriteLoading extends LookListenWriteState {}

class LookListenWriteLoaded extends LookListenWriteState {
  final List<LookListenWriteItem> items;
  final int currentItemIndex;
  final LookListenWriteItem currentItem;
  final List<String> choices;
  final String? selectedChoice;
  final AnswerStatus answerStatus;
  final int correctAnswers;
  final String animationKey;

  LookListenWriteLoaded({
    required this.items,
    required this.currentItemIndex,
    required this.currentItem,
    required this.choices,
    this.selectedChoice,
    required this.answerStatus,
    required this.correctAnswers,
    required this.animationKey,
  });

  LookListenWriteLoaded copyWith({
    List<LookListenWriteItem>? items,
    int? currentItemIndex,
    LookListenWriteItem? currentItem,
    List<String>? choices,
    String? selectedChoice,
    bool clearSelectedChoice = false,
    AnswerStatus? answerStatus,
    int? correctAnswers,
    String? animationKey,
  }) {
    return LookListenWriteLoaded(
      items: items ?? this.items,
      currentItemIndex: currentItemIndex ?? this.currentItemIndex,
      currentItem: currentItem ?? this.currentItem,
      choices: choices ?? this.choices,
      selectedChoice: clearSelectedChoice ? null : (selectedChoice ?? this.selectedChoice),
      answerStatus: answerStatus ?? this.answerStatus,
      correctAnswers: correctAnswers ?? this.correctAnswers,
      animationKey: animationKey ?? this.animationKey,
    );
  }
}

class LookListenWriteError extends LookListenWriteState {
  final String message;

  LookListenWriteError(this.message);
}

class LookListenWriteCompleted extends LookListenWriteState {
  final int totalQuestions;
  final int correctAnswers;

  LookListenWriteCompleted({
    required this.totalQuestions,
    required this.correctAnswers,
  });
}
