import 'package:equatable/equatable.dart';

/// Model for a single Write and Spell the Letter game item.
/// Phase 1: User traces [targetLetter].
/// Phase 2: User says the letter name aloud.
class WriteAndSpellItem extends Equatable {
  const WriteAndSpellItem({
    required this.displayText,
    required this.targetLetter,
    this.targetIndex = 0,
    this.promptAudio = '',
    this.letterAudio = '',
  });

  /// The full display text shown in letter cards, e.g. "Mm"
  final String displayText;

  /// The single letter to trace, e.g. "m"
  final String targetLetter;

  /// Index of targetLetter within displayText (used for dotted preview)
  final int targetIndex;

  /// Audio URL for "What letter is it?" prompt
  final String promptAudio;

  /// Audio URL for the letter pronunciation (answer audio)
  final String letterAudio;

  /// The sentence user will be evaluated on — just the uppercase letter.
  String get spokenTarget => targetLetter.toUpperCase();

  factory WriteAndSpellItem.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> dataMap =
        json['content'] is Map<String, dynamic>
            ? {...json, ...(json['content'] as Map<String, dynamic>)}
            : json;

    final targetLetter =
        (dataMap['letter'] ?? dataMap['targetLetter'] ?? '').toString().trim();
    final rawDisplayText =
        (dataMap['displayText'] ?? dataMap['text'] ?? '').toString().trim();

    final displayText = rawDisplayText.isNotEmpty
        ? rawDisplayText
        : (targetLetter.length == 1
            ? '${targetLetter.toUpperCase()}${targetLetter.toLowerCase()}'
            : targetLetter);

    return WriteAndSpellItem(
      displayText: displayText,
      targetLetter: targetLetter,
      targetIndex: _parseInt(
        dataMap['targetIndex'] ?? dataMap['target_index'],
        0,
      ),
      promptAudio:
          (dataMap['question_audio'] ??
                  dataMap['prompt_audio'] ??
                  dataMap['promptAudio'] ??
                  '')
              .toString(),
      letterAudio:
          (dataMap['letter_audio'] ??
                  dataMap['audio'] ??
                  dataMap['letterAudio'] ??
                  '')
              .toString(),
    );
  }

  static int _parseInt(dynamic value, int fallback) {
    if (value == null) return fallback;
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim()) ?? fallback;
    return fallback;
  }

  bool get isValid => targetLetter.isNotEmpty;

  @override
  List<Object?> get props => [
    displayText,
    targetLetter,
    targetIndex,
    promptAudio,
    letterAudio,
  ];
}
