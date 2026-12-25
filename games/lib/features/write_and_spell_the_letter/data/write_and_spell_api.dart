import 'package:mingo_games/core/services/game_api_service.dart';
import 'package:mingo_games/features/write_and_spell_the_letter/model/write_and_spell_item.dart';

/// API service for Game ID 31: Write and Spell the Letter
class WriteAndSpellApi {
  final GameApiService _apiService = GameApiService();
  static const int gameId = 31;

  Future<List<WriteAndSpellItem>> getItems({
    int startRecord = 0,
    int pageSize = 20,
  }) async {
    final raw = await _apiService.fetchGameData(
      gameId: gameId,
      startRecord: startRecord,
      pageSize: pageSize,
    );

    final Map<String, dynamic>? data =
        raw['data'] is Map<String, dynamic>
            ? raw['data'] as Map<String, dynamic>
            : null;
    final List<dynamic> listData = data?['listData'] as List<dynamic>? ?? [];

    final List<WriteAndSpellItem> items = [];
    for (final entry in listData) {
      if (entry is Map<String, dynamic>) {
        final item = WriteAndSpellItem.fromJson(entry);
        if (item.isValid) {
          items.add(item);
        }
      }
    }
    return items;
  }
}
