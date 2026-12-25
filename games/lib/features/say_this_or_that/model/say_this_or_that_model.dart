/// One question for "Say this or that": an object [image] plus a [thisOrThat]
/// hint ("this"/"that") that positions the pointing hand, and the [refText]
/// sentence the child must speak (scored by speech evaluation).
class SayThisOrThatItem {
  final int gameItemId;
  final int gameId;
  final int? gameLessonId;
  final String? name;
  final String image;
  final String thisOrThat;
  final String refText;

  SayThisOrThatItem({
    required this.gameItemId,
    required this.gameId,
    this.gameLessonId,
    this.name,
    required this.image,
    required this.thisOrThat,
    required this.refText,
  });

  /// Whether the hand points at a near object ("this") vs a far one ("that").
  bool get isThis => thisOrThat.trim().toLowerCase() == 'this';

  /// A usable item needs something to say (the reference sentence).
  bool get isValid => refText.trim().isNotEmpty;

  /// Parse one `listData` entry. The question lives in its `content` object
  /// (`image`, `this_or_that`, `ref_text`). Shared by the API response and
  /// mix mode (where each segment's `metadata` is a single `listData` entry).
  factory SayThisOrThatItem.fromJson(Map<String, dynamic> json) {
    final content = json['content'] as Map<String, dynamic>? ?? const {};

    String pick(List<String> keys) {
      for (final k in keys) {
        final v = content[k];
        if (v != null && v.toString().trim().isNotEmpty) {
          return v.toString().trim();
        }
      }
      return '';
    }

    return SayThisOrThatItem(
      gameItemId: json['gameItemId'] ?? 0,
      gameId: json['gameId'] ?? 0,
      gameLessonId: json['gameLessonId'],
      name: (json['name'] ?? json['gameTitle'])?.toString(),
      image: pick(['image', 'sample', 'picture']),
      thisOrThat: pick(['this_or_that', 'thisOrThat', 'type']),
      refText: pick(['ref_text', 'refText', 'sentence', 'text']),
    );
  }
}

/// API response for "Say this or that" (gameId = 30). Each `listData` entry is
/// one question.
class SayThisOrThatResponse {
  final int pageIndex;
  final int pageSize;
  final int total;
  final List<SayThisOrThatItem> items;

  SayThisOrThatResponse({
    required this.pageIndex,
    required this.pageSize,
    required this.total,
    required this.items,
  });

  factory SayThisOrThatResponse.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>?;
    final listData = data?['listData'] as List<dynamic>? ?? [];

    final items = listData
        .whereType<Map>()
        .map((entry) => SayThisOrThatItem.fromJson(entry.cast<String, dynamic>()))
        .where((it) => it.isValid)
        .toList();

    return SayThisOrThatResponse(
      pageIndex: data?['pageIndex'] ?? 1,
      pageSize: data?['pageSize'] ?? 10,
      total: data?['total'] ?? 0,
      items: items,
    );
  }
}
