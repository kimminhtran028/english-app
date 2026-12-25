import 'package:mingo_games/features/listen_and_build_sentence/model/listen_and_build_sentence_model.dart';

class ListenAndBuildSentenceHelper {
  /// Filter valid items (items that have required fields)
  static List<ListenAndBuildSentenceItem> filterValidItems(
    List<ListenAndBuildSentenceItem> items,
  ) {
    return items.where((item) {
      // Check if item has required fields
      return item.sample.isNotEmpty &&
          item.separate.isNotEmpty &&
          item.separate.length > 1;
    }).toList();
  }

  /// Shuffle the words while ensuring they're not in the same order as the answer
  static List<String> shuffleWords(List<String> words) {
    final shuffled = List<String>.from(words);
    bool isSameAsOriginal = true;
    int shuffleAttempts = 0;
    const maxShuffleAttempts = 100;

    while (isSameAsOriginal && shuffleAttempts < maxShuffleAttempts) {
      shuffled.shuffle();

      // Check if shuffled order is different from original
      isSameAsOriginal = true;
      for (int i = 0; i < shuffled.length; i++) {
        if (shuffled[i] != words[i]) {
          isSameAsOriginal = false;
          break;
        }
      }
      shuffleAttempts++;
    }

    // If still same after max attempts (very rare), manually swap first two words
    if (isSameAsOriginal && shuffled.length >= 2) {
      final temp = shuffled[0];
      shuffled[0] = shuffled[1];
      shuffled[1] = temp;
    }

    return shuffled;
  }
}




