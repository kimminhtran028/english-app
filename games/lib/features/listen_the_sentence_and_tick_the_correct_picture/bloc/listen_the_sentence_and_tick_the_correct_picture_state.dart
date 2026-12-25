import '../model/listen_the_sentence_and_tick_the_correct_picture_model.dart';

enum AnswerStatus { none, correct, wrong }

abstract class ListenTheSentenceAndTickTheCorrectPictureState {}

class ListenTheSentenceAndTickTheCorrectPictureLoading
    extends ListenTheSentenceAndTickTheCorrectPictureState {}

class ListenTheSentenceAndTickTheCorrectPictureLoaded
    extends ListenTheSentenceAndTickTheCorrectPictureState {
  final List<ListenTheSentenceAndTickTheCorrectPictureItem> items;
  final int currentIndex;
  final AnswerStatus answerStatus;
  final int? selectedIndex;
  final bool isMixMode;

  ListenTheSentenceAndTickTheCorrectPictureLoaded({
    required this.items,
    required this.currentIndex,
    this.answerStatus = AnswerStatus.none,
    this.selectedIndex,
    this.isMixMode = false,
  });

  ListenTheSentenceAndTickTheCorrectPictureItem get currentItem =>
      items[currentIndex];

  ListenTheSentenceAndTickTheCorrectPictureLoaded copyWith({
    List<ListenTheSentenceAndTickTheCorrectPictureItem>? items,
    int? currentIndex,
    AnswerStatus? answerStatus,
    int? selectedIndex,
    bool clearSelectedIndex = false,
    bool? isMixMode,
  }) {
    return ListenTheSentenceAndTickTheCorrectPictureLoaded(
      items: items ?? this.items,
      currentIndex: currentIndex ?? this.currentIndex,
      answerStatus: answerStatus ?? this.answerStatus,
      selectedIndex:
          clearSelectedIndex ? null : (selectedIndex ?? this.selectedIndex),
      isMixMode: isMixMode ?? this.isMixMode,
    );
  }
}

class ListenTheSentenceAndTickTheCorrectPictureCompleted
    extends ListenTheSentenceAndTickTheCorrectPictureState {
  final int totalQuestions;
  final int correctAnswers;

  ListenTheSentenceAndTickTheCorrectPictureCompleted({
    required this.totalQuestions,
    required this.correctAnswers,
  });
}

class ListenTheSentenceAndTickTheCorrectPictureError
    extends ListenTheSentenceAndTickTheCorrectPictureState {
  final String message;

  ListenTheSentenceAndTickTheCorrectPictureError(this.message);
}
