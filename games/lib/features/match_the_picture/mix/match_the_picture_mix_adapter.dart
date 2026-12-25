import 'package:flutter/foundation.dart';
import 'package:mingo_games/features/mix_mode/core/mix_mode_game_adapter.dart';
import 'package:mingo_games/features/match_the_picture/model/match_the_picture_model.dart';

class MatchThePictureMixAdapter extends MixModeGameAdapter<WordQuestion> {
  MatchThePictureMixAdapter({required Map<String, dynamic>? gameData})
    : super(gameData: gameData, parser: _parseWordQuestion);

  static WordQuestion? _parseWordQuestion(Map<String, dynamic> content) {
    try {
      final String? word = content['word'] as String?;
      final String? transcription = content['transcription'] as String?;
      final List<dynamic>? rawOptions = content['options'] as List<dynamic>?;
      final List<dynamic>? shuffled = content['shuffled'] as List<dynamic>?;

      if (rawOptions == null || rawOptions.isEmpty) {
        debugPrint('[MatchThePictureMix] Missing or empty options');
        return null;
      }

      final List<_IndexedOption> extractedOptions = [];
      for (int i = 0; i < rawOptions.length; i++) {
        final String? url = _extractImageUrl(rawOptions[i]);
        if (url == null) {
          debugPrint(
            '[MatchThePictureMix] Invalid option at index $i: ${rawOptions[i]}',
          );
          continue;
        }
        final String? optAudio = _extractAudioUrl(rawOptions[i]);
        extractedOptions.add(_IndexedOption(index: i, url: url, audio: optAudio));
      }

      if (extractedOptions.isEmpty) {
        debugPrint('[MatchThePictureMix] No valid answer options');
        return null;
      }

      final List<int> shuffleOrder = _extractShuffleOrder(
        shuffled,
        extractedOptions.length,
      );

      final List<_IndexedOption> orderedOptions =
          shuffleOrder.isEmpty
              ? extractedOptions
              : shuffleOrder
                  .where((int idx) => idx >= 0 && idx < extractedOptions.length)
                  .map((int idx) => extractedOptions[idx])
                  .toList();

      int? answerIndex = _extractAnswerIndex(
        content['answer'],
        extractedOptions,
      );

      if (answerIndex == null ||
          answerIndex < 0 ||
          answerIndex >= extractedOptions.length) {
        debugPrint(
          '[MatchThePictureMix] Invalid answerIndex: $answerIndex (options length: ${extractedOptions.length})',
        );
        return null;
      }

      final String? audioUrl = content['audio'] as String?;

      final int correctDisplayIndex =
          shuffleOrder.isEmpty
              ? answerIndex
              : shuffleOrder.indexOf(answerIndex);

      final List<AnswerOption> answerOptions = [
        for (int i = 0; i < orderedOptions.length; i++)
          AnswerOption(
            imagePath: orderedOptions[i].url,
            isCorrect: i == correctDisplayIndex,
            audio: orderedOptions[i].audio,
          ),
      ];

      if (correctDisplayIndex == -1 ||
          correctDisplayIndex >= answerOptions.length) {
        debugPrint(
          '[MatchThePictureMix] Correct option not found after shuffle',
        );
        return null;
      }

      final String phonetic = MixModeTextUtils.normalizePhonetic(
        transcription ?? '',
      );

      final String displayWord =
          (word?.trim().isNotEmpty == true)
              ? word!.trim()
              : (phonetic.isNotEmpty ? phonetic : '');

      if (displayWord.isEmpty) {
        debugPrint('[MatchThePictureMix] Empty display word');
        return null;
      }

      debugPrint(
        '[MatchThePictureMix] Parsed question: word="$displayWord", options=${answerOptions.length}, answerIndex=$answerIndex, shuffled=${shuffleOrder.isNotEmpty}',
      );

      return WordQuestion(
        word: displayWord,
        phonetic: phonetic,
        audio: audioUrl,
        answers: answerOptions,
      );
    } catch (e, stackTrace) {
      debugPrint('[MatchThePictureMix] Parse error: $e\n$stackTrace');
      return null;
    }
  }

  static String? _extractImageUrl(dynamic raw) {
    if (raw is String && raw.trim().isNotEmpty) return raw.trim();
    if (raw is Map) {
      for (final key in ['image', 'imageUrl', 'url', 'path']) {
        final dynamic value = raw[key];
        if (value is String && value.trim().isNotEmpty) return value.trim();
      }
    }
    return null;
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

  static int? _extractAnswerIndex(
    dynamic answer,
    List<_IndexedOption> options,
  ) {
    if (answer is int) return answer;
    if (answer is String) {
      final String needle = answer.trim();
      final found = options.indexWhere((opt) => opt.url == needle);
      return found == -1 ? null : found;
    }
    return null;
  }
}

class _IndexedOption {
  _IndexedOption({required this.index, required this.url, this.audio});

  final int index;
  final String url;
  final String? audio;
}
