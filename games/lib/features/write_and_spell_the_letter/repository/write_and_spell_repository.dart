import 'package:mingo_games/core/logging/logger_service.dart';
import 'package:mingo_games/features/write_and_spell_the_letter/data/write_and_spell_api.dart';
import 'package:mingo_games/features/write_and_spell_the_letter/model/write_and_spell_item.dart';

class WriteAndSpellRepository {
  WriteAndSpellRepository({WriteAndSpellApi? api})
      : _api = api ?? WriteAndSpellApi();

  final WriteAndSpellApi _api;

  /// Returns items for standalone mode using real API data (Game ID 31).
  Future<List<WriteAndSpellItem>> getItems({
    int startRecord = 0,
    int pageSize = 20,
  }) async {
    try {
      return await _api.getItems(
        startRecord: startRecord,
        pageSize: pageSize,
      );
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in WriteAndSpellRepository.getItems',
      );
      return <WriteAndSpellItem>[];
    }
  }

  /// Parse items from Mix Mode segment gameData.
  List<WriteAndSpellItem> parseFromGameData(Map<String, dynamic> gameData) {
    final item = WriteAndSpellItem.fromJson(gameData);
    return item.isValid ? [item] : [];
  }
}
