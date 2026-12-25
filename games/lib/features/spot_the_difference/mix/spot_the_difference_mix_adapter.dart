import 'package:flutter/foundation.dart';
import 'package:mingo_games/features/mix_mode/core/mix_mode_game_adapter.dart';
import 'package:mingo_games/features/spot_the_difference/model/spot_the_difference_model.dart';

class SpotTheDifferenceMixAdapter extends MixModeGameAdapter<WordQuestion> {
  SpotTheDifferenceMixAdapter({required Map<String, dynamic>? gameData})
    : super(gameData: gameData, parser: _parseWordQuestion);

  static WordQuestion? _parseWordQuestion(Map<String, dynamic> raw) {
    try {
      final Map<String, dynamic> content =
          raw['content'] is Map
              ? Map<String, dynamic>.from(raw['content'] as Map)
              : raw;
      final String word = (content['word'] as String? ?? '').trim();
      if (word.isEmpty) {
        debugPrint('[SpotTheDifferenceMix] Missing word');
        return null;
      }

      final String? transcription = content['transcription'] as String?;
      final List<dynamic>? rawOptions = content['options'] as List<dynamic>?;
      final List<dynamic>? shuffled = content['shuffled'] as List<dynamic>?;

      if (rawOptions == null || rawOptions.isEmpty) {
        debugPrint('[SpotTheDifferenceMix] Missing or empty options');
        return null;
      }

      final List<_IndexedOption> extractedOptions = [];
      for (int i = 0; i < rawOptions.length; i++) {
        final String? text = _extractText(rawOptions[i]);
        if (text == null) {
          debugPrint('[SpotTheDifferenceMix] Invalid option at index $i: ${rawOptions[i]}');
          continue;
        }
        final String? optAudio = _extractAudioUrl(rawOptions[i]);
        extractedOptions.add(_IndexedOption(index: i, text: text, audio: optAudio));
      }

      if (extractedOptions.isEmpty) {
        debugPrint('[SpotTheDifferenceMix] No valid answer options');
        return null;
      }

      final List<int> shuffleOrder = _extractShuffleOrder(shuffled, extractedOptions.length);

      final List<_IndexedOption> orderedOptions =
          shuffleOrder.isEmpty
              ? extractedOptions
              : shuffleOrder
                  .where((int idx) => idx >= 0 && idx < extractedOptions.length)
                  .map((int idx) => extractedOptions[idx])
                  .toList();

      int? answerIndex = _extractAnswerIndex(content['answer'], extractedOptions);

      if (answerIndex == null || answerIndex < 0 || answerIndex >= extractedOptions.length) {
        debugPrint('[SpotTheDifferenceMix] Invalid answerIndex: $answerIndex');
        return null;
      }

      final String? audioUrl = content['audio'] as String?;

      final int correctDisplayIndex =
          shuffleOrder.isEmpty ? answerIndex : shuffleOrder.indexOf(answerIndex);

      final List<AnswerOption> answerOptions = [
        for (int i = 0; i < orderedOptions.length; i++)
          AnswerOption(
            text: orderedOptions[i].text,
            isCorrect: i == correctDisplayIndex,
            audio: orderedOptions[i].audio,
          ),
      ];

      if (correctDisplayIndex == -1 || correctDisplayIndex >= answerOptions.length) {
        debugPrint('[SpotTheDifferenceMix] Correct option not found after shuffle');
        return null;
      }

      final String phonetic = MixModeTextUtils.normalizePhonetic(transcription ?? '');

      debugPrint(
        '[SpotTheDifferenceMix] Parsed question: word="$word", options=${answerOptions.length}',
      );

      return WordQuestion(
        word: word,
        phonetic: phonetic,
        audio: audioUrl,
        answers: answerOptions,
      );
    } catch (e, stackTrace) {
      debugPrint('[SpotTheDifferenceMix] Parse error: $e\n$stackTrace');
      return null;
    }
  }

  static String? _extractText(dynamic raw) {
    if (raw is String && raw.trim().isNotEmpty) return raw.trim();
    if (raw is Map) {
      final dynamic textValue = raw['text'];
      if (textValue is String && textValue.trim().isNotEmpty) {
        return textValue.trim();
      }
      final dynamic imageValue = raw['image'];
      if (imageValue is String && imageValue.trim().isNotEmpty) {
        return _deriveTextFromImageUrl(imageValue.trim());
      }
    }
    return null;
  }

  static String? _deriveTextFromImageUrl(String url) {
    final Uri? uri = Uri.tryParse(url);
    final List<String> segments =
        (uri?.pathSegments ?? const <String>[])
            .where((String s) => s.isNotEmpty)
            .toList();
    if (segments.length >= 2) {
      final String parent = segments[segments.length - 2];
      if (parent.isNotEmpty) return parent;
    }
    final String last = segments.isNotEmpty ? segments.last : url;
    final int dot = last.lastIndexOf('.');
    return dot > 0 ? last.substring(0, dot) : last;
  }

  static String? _extractAudioUrl(dynamic raw) {
    if (raw is Map) {
      final dynamic value = raw['audio'];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }

  static List<int> _extractShuffleOrder(dynamic shuffled, int length) {
    if (shuffled is! List) return const [];
    final List<int> indices = [];
    for (final dynamic value in shuffled) {
      if (value is int) indices.add(value);
    }
    if (indices.length != length) return const [];
    return indices;
  }

  static int? _extractAnswerIndex(dynamic answer, List<_IndexedOption> options) {
    if (answer is int) return answer;
    if (answer is String) {
      final String needle = answer.trim();
      final found = options.indexWhere((opt) => opt.text == needle);
      return found == -1 ? null : found;
    }
    return null;
  }
}

class _IndexedOption {
  _IndexedOption({required this.index, required this.text, this.audio});

  final int index;
  final String text;
  final String? audio;
}
