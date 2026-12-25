import '../model/listen_and_tick_the_correct_picture_model.dart';

enum AnswerStatus { none, correct, wrong }

abstract class ListenAndTickTheCorrectPictureState {}

class ListenAndTickTheCorrectPictureLoading
    extends ListenAndTickTheCorrectPictureState {}

class ListenAndTickTheCorrectPictureLoaded
    extends ListenAndTickTheCorrectPictureState {
  final List<ListenAndTickTheCorrectPictureItem> items;
  final int currentIndex;
  final AnswerStatus answerStatus;
  final int? selectedIndex;
  final bool isMixMode;

  ListenAndTickTheCorrectPictureLoaded({
    required this.items,
    required this.currentIndex,
    this.answerStatus = AnswerStatus.none,
    this.selectedIndex,
    this.isMixMode = false,
  });

  ListenAndTickTheCorrectPictureItem get currentItem => items[currentIndex];

  ListenAndTickTheCorrectPictureLoaded copyWith({
    List<ListenAndTickTheCorrectPictureItem>? items,
    int? currentIndex,
    AnswerStatus? answerStatus,
    int? selectedIndex,
    bool clearSelectedIndex = false,
    bool? isMixMode,
  }) {
    return ListenAndTickTheCorrectPictureLoaded(
      items: items ?? this.items,
      currentIndex: currentIndex ?? this.currentIndex,
      answerStatus: answerStatus ?? this.answerStatus,
      selectedIndex:
          clearSelectedIndex ? null : (selectedIndex ?? this.selectedIndex),
      isMixMode: isMixMode ?? this.isMixMode,
    );
  }
}

class ListenAndTickTheCorrectPictureCompleted
    extends ListenAndTickTheCorrectPictureState {
  final int totalQuestions;
  final int correctAnswers;

  ListenAndTickTheCorrectPictureCompleted({
    required this.totalQuestions,
    required this.correctAnswers,
  });
}

class ListenAndTickTheCorrectPictureError
    extends ListenAndTickTheCorrectPictureState {
  final String message;

  ListenAndTickTheCorrectPictureError(this.message);
}
