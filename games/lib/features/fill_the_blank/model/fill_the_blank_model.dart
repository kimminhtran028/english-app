/// Segment of a Fill the Blank item: either a fixed (given) letter or an input blank.
class FillTheBlankSegment {
  final String type; // "text" | "input"
  final String value;

  FillTheBlankSegment({
    required this.type,
    required this.value,
  });

  bool get isText => type == 'text';
  bool get isInput => type == 'input';
}

/// One question for Fill the Blank: an image + audio and a word rendered as tiles,
/// some given (`text`) and some to type (`input`). The i-th input tile's correct
/// letter is `answers[i]` (left-to-right).
class FillTheBlankItem {
  final int? gameItemId;
  final int? gameId;
  final int? gameLessonId;
  final List<FillTheBlankSegment> segments;
  final List<String> answers;
  final String? sample; // image URL (nullable)
  final String? audio; // audio URL (nullable)

  /// Reference text straight from the API's `content.refText`, when it sends
  /// one. Null for content that doesn't carry it — read [speechRefText] rather
  /// than this to get the text actually used for scoring.
  final String? refText;

  FillTheBlankItem({
    this.gameItemId,
    this.gameId,
    this.gameLessonId,
    required this.segments,
    required this.answers,
    this.sample,
    this.audio,
    this.refText,
  });

  /// Segment indexes of the input blanks, in order.
  List<int> get inputIndexes {
    final result = <int>[];
    for (int i = 0; i < segments.length; i++) {
      if (segments[i].isInput) result.add(i);
    }
    return result;
  }

  /// Number of blanks the child must type.
  int get inputCount => inputIndexes.length;

  /// Whether [typed] (in input order) matches every blank's answer,
  /// compared case-insensitively after trimming.
  bool matches(List<String> typed) {
    if (typed.length != inputCount) return false;
    if (answers.length < inputCount) return false;
    for (int i = 0; i < inputCount; i++) {
      final a = typed[i].trim().toLowerCase();
      final b = answers[i].trim().toLowerCase();
      if (a.isEmpty || a != b) return false;
    }
    return true;
  }

  /// A valid item has at least one input blank and an answer for each blank.
  bool get isValid => inputCount > 0 && answers.length >= inputCount;

  /// The text the child's reading is scored against, and the text the score
  /// screen highlights word-by-word: the API's [refText] when the content
  /// carries one, otherwise the word rebuilt from the segments.
  ///
  /// Scoring and display must use the same string — the API returns its
  /// per-word results in the order of whatever refText it was given.
  String get speechRefText {
    final r = refText?.trim();
    if (r != null && r.isNotEmpty) return r;
    return word;
  }

  /// The whole word with every blank filled in by its answer.
  String get word {
    final buffer = StringBuffer();
    int inputOrdinal = 0;
    for (final seg in segments) {
      if (seg.isText) {
        buffer.write(seg.value);
      } else {
        if (inputOrdinal < answers.length) buffer.write(answers[inputOrdinal]);
        inputOrdinal++;
      }
    }
    return buffer.toString().trim();
  }

  /// Build the option letters shown as tappable buttons: one button per blank
  /// (the answer letter for each blank, duplicates kept so a word needing the
  /// same letter twice still has enough buttons) plus one random distractor
  /// ([randomLetter], skipped if it is already an answer), then shuffled.
  List<String> buildChoices(String randomLetter) {
    final correct = <String>[];
    for (int i = 0; i < answers.length && i < inputCount; i++) {
      final t = answers[i].trim();
      if (t.isNotEmpty) correct.add(t);
    }
    if (correct.isEmpty) return [randomLetter.trim()];
    final choices = <String>[...correct];
    final r = randomLetter.trim();
    if (r.isNotEmpty && !correct.contains(r)) choices.add(r);
    choices.shuffle();
    return choices;
  }

  static List<FillTheBlankSegment> _parseSegments(dynamic segmentsRaw) {
    final segments = <FillTheBlankSegment>[];
    if (segmentsRaw is List) {
      for (final e in segmentsRaw) {
        if (e is! Map) continue;
        final type = (e['type'] as String?) ?? 'text';
        final value = (e['value'] as String?) ?? '';
        segments.add(FillTheBlankSegment(type: type, value: value));
      }
    }
    return segments;
  }

  /// Reads `content.refText`, treating blank/whitespace-only values as absent
  /// so [speechRefText] falls back to the word built from the segments.
  static String? _parseRefText(Map<String, dynamic> content) {
    final raw = content['refText'];
    if (raw == null) return null;
    final text = raw.toString().trim();
    return text.isEmpty ? null : text;
  }

  static List<String> _parseAnswers(dynamic answersRaw) {
    final answers = <String>[];
    if (answersRaw is List) {
      for (final a in answersRaw) {
        if (a != null && a.toString().trim().isNotEmpty) {
          answers.add(a.toString().trim());
        }
      }
    }
    return answers;
  }

  /// Parse from a raw `content` map (used by the mix-mode adapter).
  /// Returns null when the content has no usable blank.
  static FillTheBlankItem? fromContent(Map<String, dynamic> content) {
    final segments = _parseSegments(content['segments']);
    final answers = _parseAnswers(content['answers']);
    final sample = content['sample'] as String?;
    final audio = content['audio'] as String?;

    final item = FillTheBlankItem(
      segments: segments,
      answers: answers,
      sample: sample?.trim().isNotEmpty == true ? sample : null,
      audio: audio?.trim().isNotEmpty == true ? audio : null,
      refText: _parseRefText(content),
    );
    return item.isValid ? item : null;
  }

  /// Parse from an API item (with nested `content`).
  factory FillTheBlankItem.fromJson(Map<String, dynamic> json) {
    final content = json['content'] as Map<String, dynamic>? ?? {};
    final sample = content['sample'] as String?;
    final audio = content['audio'] as String?;

    return FillTheBlankItem(
      gameItemId: json['gameItemId'] as int?,
      gameId: json['gameId'] as int?,
      gameLessonId: json['gameLessonId'] as int?,
      segments: _parseSegments(content['segments']),
      answers: _parseAnswers(content['answers']),
      sample: sample?.trim().isNotEmpty == true ? sample : null,
      audio: audio?.trim().isNotEmpty == true ? audio : null,
      refText: _parseRefText(content),
    );
  }
}

/// API response for Fill the Blank (gameId = 29).
class FillTheBlankResponse {
  final int pageIndex;
  final int pageSize;
  final int total;
  final List<FillTheBlankItem> items;

  FillTheBlankResponse({
    required this.pageIndex,
    required this.pageSize,
    required this.total,
    required this.items,
  });

  factory FillTheBlankResponse.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>?;
    final listData = data?['listData'] as List<dynamic>? ?? [];

    return FillTheBlankResponse(
      pageIndex: data?['pageIndex'] ?? 1,
      pageSize: data?['pageSize'] ?? 10,
      total: data?['total'] ?? 0,
      items: listData
          .map(
            (item) => FillTheBlankItem.fromJson(item as Map<String, dynamic>),
          )
          .where((item) => item.isValid)
          .toList(),
    );
  }
}
