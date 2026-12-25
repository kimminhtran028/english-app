import 'package:flutter/material.dart';
import 'package:mingo_games/utils/speech_evaluation_service.dart';

enum SpeechFeedbackStatus { correct, incorrect }

class KeywordColorData {
  final String text;
  final String? color;
  KeywordColorData({required this.text, this.color});
}

class SpeechFeedbackHelper {
  static const Color defaultCorrectColor = Color(0xFF3DC485);
  static const Color defaultIncorrectColor = Color(0xFFE05348);

  static List<TextSpan> buildSpeechFeedbackSpans({
    required String sentence,
    required String userAnswer,
    required SpeechFeedbackStatus status,
    List<SpeechEvalWord>? evaluationResult,
    List<KeywordColorData> keywordData = const [],
    Color correctColor = defaultCorrectColor,
    Color incorrectColor = defaultIncorrectColor,
  }) {
    final hasAnswer = userAnswer.isNotEmpty;
    final sentenceWords = sentence.split(RegExp(r'\s+'));
    final userWords =
        hasAnswer ? userAnswer.trim().split(RegExp(r'\s+')) : <String>[];
    final spans = <TextSpan>[];

    Color parseColor(String colorString) {
      try {
        final buffer = StringBuffer();
        if (colorString.length == 6 || colorString.length == 7) {
          buffer.write('ff');
        }
        buffer.write(colorString.replaceFirst('#', ''));
        return Color(int.parse(buffer.toString(), radix: 16));
      } catch (e) {
        return correctColor;
      }
    }

    if (status == SpeechFeedbackStatus.correct) {
      for (int i = 0; i < sentenceWords.length; i++) {
        final currentWordText = sentenceWords[i];
        final cleanWord = currentWordText.toLowerCase().replaceAll(
          RegExp(r'[^\w]'),
          '',
        );

        // Use index-based matching (API returns words in same order as refText)
        SpeechEvalWord? evalWord;
        if (evaluationResult != null && i < evaluationResult.length) {
          evalWord = evaluationResult[i];
        }

        if (evalWord != null && evalWord.phonemes.isNotEmpty) {
          // We have detailed phoneme info.
          // Try to map phonemes to characters.

          final List<TextSpan> wordSpans = [];
          final letters = currentWordText.split('');
          final phonemes = evalWord.phonemes;

          if (phonemes.length == letters.length) {
            // Perfect mapping assumption
            for (int j = 0; j < letters.length; j++) {
              final p = phonemes[j];
              wordSpans.add(
                TextSpan(
                  text: letters[j],
                  style: TextStyle(
                    color:
                        p.color != null ? parseColor(p.color!) : correctColor,
                  ),
                ),
              );
            }
          } else {
            // Mismatch. Distribute phonemes to letters.
            for (int j = 0; j < letters.length; j++) {
              final phonemeIndex =
                  (j / letters.length * phonemes.length).floor();
              final p =
                  phonemes[phonemeIndex < phonemes.length
                      ? phonemeIndex
                      : phonemes.length - 1];
              wordSpans.add(
                TextSpan(
                  text: letters[j],
                  style: TextStyle(
                    color:
                        p.color != null ? parseColor(p.color!) : correctColor,
                  ),
                ),
              );
            }
          }

          if (i > 0) spans.add(const TextSpan(text: ' '));
          spans.addAll(wordSpans);
        } else {
          // Fallback to keyword data or default
          Color color = correctColor;

          // Find if this word matches any keyword with a color (from static data)
          for (final k in keywordData) {
            if (k.text.toLowerCase() == cleanWord && k.color != null) {
              color = parseColor(k.color!);
              break;
            }
          }

          if (i > 0) spans.add(const TextSpan(text: ' '));
          spans.add(
            TextSpan(
              text: sentenceWords[i],
              style: TextStyle(color: color, ),
            ),
          );
        }
      }
    } else if (hasAnswer) {
      for (int i = 0; i < userWords.length; i++) {
        Color color = incorrectColor;
        if (i < sentenceWords.length) {
          final expected = sentenceWords[i].toLowerCase().replaceAll(
            RegExp(r'[^\w]'),
            '',
          );
          final spoken = userWords[i].toLowerCase().replaceAll(
            RegExp(r'[^\w]'),
            '',
          );
          if (expected == spoken) {
            color = correctColor;
          }
        }

        if (i > 0) spans.add(const TextSpan(text: ' '));
        spans.add(
          TextSpan(
            text: userWords[i],
            style: TextStyle(color: color, ),
          ),
        );
      }

      // If user spoke fewer words than sentence, maybe append remaining as hints?
      // Current logic in original file doesn't seem to do this for incorrect state,
      // it just shows what user spoke.
    }

    return spans;
  }
}
