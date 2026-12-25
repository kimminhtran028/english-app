import 'package:mingo_games/features/mix_mode/core/mix_mode_game_adapter.dart';
import '../model/look_listen_write_model.dart';

class LookListenWriteMixAdapter extends MixModeGameAdapter<LookListenWriteItem> {
  LookListenWriteMixAdapter({required Map<String, dynamic>? gameData})
      : super(gameData: gameData, parser: _parseItem);

  static LookListenWriteItem? _parseItem(Map<String, dynamic> content) {
    final segmentsRaw = content['segments'];
    final answersRaw = content['answers'];
    final sample = content['sample'] as String?;
    final audio = content['audio'] as String?;

    if (segmentsRaw is! List || segmentsRaw.isEmpty) return null;

    final segments = <LookListenWriteSegment>[];
    for (final e in segmentsRaw) {
      if (e is! Map) continue;
      final type = (e['type'] as String?) ?? 'text';
      final value = (e['value'] as String?) ?? '';
      segments.add(LookListenWriteSegment(type: type, value: value));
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
      segments: segments,
      answers: answers,
      sample: sample?.trim().isNotEmpty == true ? sample : null,
      audio: audio?.trim().isNotEmpty == true ? audio : null,
    );
  }
}
