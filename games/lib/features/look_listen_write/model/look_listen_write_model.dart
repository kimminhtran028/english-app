/// Segment of a Look, listen and write item: either fixed text or an input blank.
class LookListenWriteSegment {
  final String type; // "text" | "input"
  final String value;

  LookListenWriteSegment({
    required this.type,
    required this.value,
  });

  bool get isText => type == 'text';
  bool get isInput => type == 'input';
}

/// One question for Look, listen and write: built from API content (segments, answers, sample, audio).
class LookListenWriteItem {
  final int? gameItemId;
  final int? gameId;
  final int? gameLessonId;
  final List<LookListenWriteSegment> segments;
  final List<String> answers;
  final String? sample; // image URL (có thể null từ API)
  final String? audio; // audio URL

  LookListenWriteItem({
    this.gameItemId,
    this.gameId,
    this.gameLessonId,
    required this.segments,
    required this.answers,
    this.sample,
    this.audio,
  });

  /// Parse từ API item (có content nested).
  factory LookListenWriteItem.fromJson(Map<String, dynamic> json) {
    final content = json['content'] as Map<String, dynamic>? ?? {};
    final segmentsRaw = content['segments'];
    final answersRaw = content['answers'];
    final sample = content['sample'] as String?;
    final audio = content['audio'] as String?;

    final segments = <LookListenWriteSegment>[];
    if (segmentsRaw is List) {
      for (final e in segmentsRaw) {
        if (e is! Map) continue;
        final type = (e['type'] as String?) ?? 'text';
        final value = (e['value'] as String?) ?? '';
        segments.add(LookListenWriteSegment(type: type, value: value));
      }
    }

    final answers = <String>[];
    if (answersRaw is List) {
      for (final a in answersRaw) {
        if (a != null && a.toString().trim().isNotEmpty) {
          answers.add(a.toString().trim());
        }
      }
    }

    return LookListenWriteItem(
      gameItemId: json['gameItemId'] as int?,
      gameId: json['gameId'] as int?,
      gameLessonId: json['gameLessonId'] as int?,
      segments: segments,
      answers: answers,
      sample: sample?.trim().isNotEmpty == true ? sample : null,
      audio: audio?.trim().isNotEmpty == true ? audio : null,
    );
  }

  /// Correct value for the (first) input slot.
  String get correctAnswer =>
      answers.isNotEmpty ? answers.first : '';

  /// Index of the single input segment (for UI blank/choice).
  int get inputSegmentIndex {
    for (int i = 0; i < segments.length; i++) {
      if (segments[i].isInput) return i;
    }
    return -1;
  }

  /// Whether the input blank starts the sentence (no non-empty text before it).
  /// Drives decoy casing: uppercase at the start, lowercase elsewhere.
  bool get isInputAtSentenceStart {
    final index = inputSegmentIndex;
    if (index < 0) return false;
    for (int i = 0; i < index; i++) {
      if (segments[i].isText && segments[i].value.trim().isNotEmpty) {
        return false;
      }
    }
    return true;
  }

  /// Build choices: answers (normalized) + one random letter from alphabet, then shuffle.
  List<String> buildChoices(String randomLetter) {
    final correctSet = answers.map((a) => a.trim()).where((a) => a.isNotEmpty).toSet();
    if (correctSet.isEmpty) return [randomLetter];
    final choices = <String>[...correctSet];
    final r = randomLetter.trim();
    if (r.isNotEmpty && !correctSet.contains(r)) choices.add(r);
    choices.shuffle();
    return choices;
  }
}

/// API response cho Look, listen and write (gameId = 10).
class LookListenWriteResponse {
  final int pageIndex;
  final int pageSize;
  final int total;
  final List<LookListenWriteItem> items;

  LookListenWriteResponse({
    required this.pageIndex,
    required this.pageSize,
    required this.total,
    required this.items,
  });

  factory LookListenWriteResponse.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>?;
    final listData = data?['listData'] as List<dynamic>? ?? [];

    return LookListenWriteResponse(
      pageIndex: data?['pageIndex'] ?? 1,
      pageSize: data?['pageSize'] ?? 10,
      total: data?['total'] ?? 0,
      items: listData
          .map(
            (item) => LookListenWriteItem.fromJson(
              item as Map<String, dynamic>,
            ),
          )
          .toList(),
    );
  }
}
