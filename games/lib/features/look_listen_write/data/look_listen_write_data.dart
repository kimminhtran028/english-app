import 'dart:math';

final _random = Random();

const _letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';

/// Pick one random letter from alphabet, optionally different from [exclude].
String pickRandomLetter([String? exclude]) {
  final excludeUpper = exclude?.trim();
  final candidates = _letters
      .split('')
      .where((c) => excludeUpper == null || c != excludeUpper)
      .toList();
  if (candidates.isEmpty) return 'A';
  return candidates[_random.nextInt(candidates.length)];
}

/// Pick a wrong letter for choices: one random letter not in [answers].
///
/// The casing mirrors where the input blank sits in the sentence so the decoy
/// can't be told apart from the correct answer by case alone: pass
/// [uppercase] true when the blank starts the sentence, false otherwise.
String pickWrongLetter(List<String> answers, {bool uppercase = false}) {
  // Match case-insensitively. [_letters] is uppercase and the decoy is cased
  // only on the way out, so comparing raw answers here would let 'B' survive
  // as a candidate for the answer 'b' and then come back lowercased as 'b' —
  // the correct answer handed over as the decoy.
  final set = answers
      .map((a) => a.trim().toUpperCase())
      .where((a) => a.isNotEmpty)
      .toSet();
  final candidates = _letters.split('').where((c) => !set.contains(c)).toList();
  final letter = candidates.isEmpty
      ? (set.contains('A') ? 'B' : 'A')
      : candidates[_random.nextInt(candidates.length)];
  return uppercase ? letter.toUpperCase() : letter.toLowerCase();
}
