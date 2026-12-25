import 'package:mingo_games/features/wordgame/model/wordgame_model.dart';

/// Helper class for WordGame logic and validation
class WordGameHelper {
  /// Filter valid WordGame items
  /// Valid items must have:
  /// - Non-empty word
  /// - Valid sample image URL
  static List<WordGameItem> filterValidItems(List<WordGameItem> items) {
    return items.where((item) {
      // Check if word is not empty
      final hasWord = item.word.isNotEmpty;

      // Check if sample image exists and is valid
      final hasSample = item.sample != null && item.sample!.isNotEmpty;

      return hasWord && hasSample;
    }).toList();
  }

  /// Validate if a word contains only letters
  static bool isValidWord(String word) {
    if (word.isEmpty) return false;

    // Check if word contains only alphabetic characters
    final wordPattern = RegExp(r'^[a-zA-Z]+$');
    return wordPattern.hasMatch(word);
  }

  /// Shuffle letters of a word
  static List<String> shuffleWord(String word) {
    final letters = word.toUpperCase().split('');
    letters.shuffle();
    return letters;
  }

  /// Check if user's answer matches the correct word
  static bool checkAnswer(List<String> userAnswer, String correctWord) {
    if (userAnswer.length != correctWord.length) return false;

    final userString = userAnswer.join('').toUpperCase();
    final correctString = correctWord.toUpperCase();

    return userString == correctString;
  }

  /// Get hint for a word (first letter)
  static String? getHint(String word) {
    if (word.isEmpty) return null;
    return word[0].toUpperCase();
  }

  /// Calculate difficulty based on word length
  static String calculateDifficulty(String word) {
    final length = word.length;

    if (length <= 3) return 'easy';
    if (length <= 5) return 'medium';
    return 'hard';
  }
}
