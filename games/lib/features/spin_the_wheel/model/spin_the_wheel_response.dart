/// Envelope parser for the Spin the Wheel API (gameId 25).
///
/// The wheel is a CONTAINER game: its `content.items[]` are not its own
/// content but a list of CHILD games, each tagged with a `subGameId` (the real
/// game id, e.g. 9 = Complete the Sentence). This parser flattens every
/// listData entry into a list of "child gameData" maps — one per segment —
/// shaped exactly like a normal per-game listData entry so the child screens
/// can read `gameData['content']` unchanged.
///
/// Standalone (`GET /app-game/25/all`) and mix mode (metadata injected with
/// gameId 25) both converge on this same shape via [wrapEntry].
class SpinTheWheelResponse {
  final int pageIndex;
  final int pageSize;
  final int total;

  /// Already flattened & wrapped: each element is the gameData of one wheel
  /// segment (one child game).
  final List<Map<String, dynamic>> items;

  const SpinTheWheelResponse({
    required this.pageIndex,
    required this.pageSize,
    required this.total,
    required this.items,
  });

  factory SpinTheWheelResponse.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>?;
    final listData = data?['listData'] as List<dynamic>? ?? const [];
    final items = <Map<String, dynamic>>[];
    for (final entry in listData) {
      if (entry is Map) {
        items.addAll(wrapEntry(Map<String, dynamic>.from(entry)));
      }
    }
    return SpinTheWheelResponse(
      pageIndex: data?['pageIndex'] ?? 1,
      pageSize: data?['pageSize'] ?? 0,
      total: data?['total'] ?? 0,
      items: items,
    );
  }

  /// Wraps ONE listData entry's `content.items` into a gameData map per
  /// segment. The returned map's `gameId` is the child's `subGameId` so the
  /// wheel can route each segment to the right game and the child reads its
  /// own id. The container's `gameItemId` is preserved on every segment so the
  /// whole wheel is scored under one lesson item.
  static List<Map<String, dynamic>> wrapEntry(Map<String, dynamic> entry) {
    final containerItemId = entry['gameItemId'];
    final lessonId = entry['gameLessonId'];
    final content = entry['content'] as Map<String, dynamic>?;
    final rawItems = content?['items'] as List<dynamic>? ?? const [];
    return [
      for (final raw in rawItems)
        if (raw is Map)
          <String, dynamic>{
            'gameItemId': containerItemId,
            'gameId': raw['subGameId'], // route by child game
            'gameLessonId': lessonId,
            'name': entry['gameTitle'] ?? entry['name'],
            'content': Map<String, dynamic>.from(raw)..remove('subGameId'),
          },
    ];
  }
}
