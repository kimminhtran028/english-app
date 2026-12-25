import 'package:mingo_games/features/listen_and_circle/model/listen_and_circle_model.dart';
import 'package:equatable/equatable.dart';

enum ListenAndCircleAnswerStatus { selecting, correct, wrong }

abstract class ListenAndCircleState extends Equatable {
  const ListenAndCircleState();

  @override
  List<Object?> get props => <Object?>[];
}

class ListenAndCircleLoading extends ListenAndCircleState {
  const ListenAndCircleLoading();
}

class ListenAndCircleLoaded extends ListenAndCircleState {
  const ListenAndCircleLoaded({
    required this.items,
    required this.currentItemIndex,
    required this.currentItem,
    this.selectedIndex,
    this.answerStatus = ListenAndCircleAnswerStatus.selecting,
    this.isMixMode = false,
    this.correctAnswers = 0,
  });

  final List<ListenAndCircleItem> items;
  final int currentItemIndex;
  final ListenAndCircleItem currentItem;
  final int? selectedIndex;
  final ListenAndCircleAnswerStatus answerStatus;
  final bool isMixMode;
  final int correctAnswers;

  bool get canSelect => answerStatus == ListenAndCircleAnswerStatus.selecting;

  bool get isLastItem => currentItemIndex == items.length - 1;

  ListenAndCircleLoaded copyWith({
    List<ListenAndCircleItem>? items,
    int? currentItemIndex,
    ListenAndCircleItem? currentItem,
    int? selectedIndex,
    bool clearSelectedIndex = false,
    ListenAndCircleAnswerStatus? answerStatus,
    bool? isMixMode,
    int? correctAnswers,
  }) {
    return ListenAndCircleLoaded(
      items: items ?? this.items,
      currentItemIndex: currentItemIndex ?? this.currentItemIndex,
      currentItem: currentItem ?? this.currentItem,
      selectedIndex:
          clearSelectedIndex ? null : selectedIndex ?? this.selectedIndex,
      answerStatus: answerStatus ?? this.answerStatus,
      isMixMode: isMixMode ?? this.isMixMode,
      correctAnswers: correctAnswers ?? this.correctAnswers,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    items,
    currentItemIndex,
    currentItem,
    selectedIndex,
    answerStatus,
    isMixMode,
    correctAnswers,
  ];
}

class ListenAndCircleCompleted extends ListenAndCircleState {
  const ListenAndCircleCompleted({
    required this.totalQuestions,
    required this.correctAnswers,
  });

  final int totalQuestions;
  final int correctAnswers;

  @override
  List<Object?> get props => <Object?>[totalQuestions, correctAnswers];
}

class ListenAndCircleError extends ListenAndCircleState {
  const ListenAndCircleError(this.message);

  final String message;

  @override
  List<Object?> get props => <Object?>[message];
}
