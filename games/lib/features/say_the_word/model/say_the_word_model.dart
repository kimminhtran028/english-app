class SayTheWordItem {
  final int gameItemId;
  final int gameId;
  final int? gameLessonId;
  final String? name;
  final Map<String, dynamic> content;

  SayTheWordItem({
    required this.gameItemId,
    required this.gameId,
    this.gameLessonId,
    this.name,
    required this.content,
  });

  factory SayTheWordItem.fromJson(Map<String, dynamic> json) {
    return SayTheWordItem(
      gameItemId: json['gameItemId'] ?? 0,
      gameId: json['gameId'] ?? 0,
      gameLessonId: json['gameLessonId'],
      name: json['name'],
      content: json['content'] ?? {},
    );
  }

  /// Get the text to display
  String get text => content['text']?.toString() ?? '';

  /// Get the image URL
  String? get image => content['image']?.toString();

  /// Get the audio URL
  String? get audio => content['audio']?.toString();
}

class SayTheWordRound {
  final int gameItemId;
  final int gameId;
  final int? gameLessonId;
  final String? name;
  final String? backgroundImage;
  final List<Map<String, dynamic>> items;

  const SayTheWordRound({
    required this.gameItemId,
    required this.gameId,
    this.gameLessonId,
    this.name,
    this.backgroundImage,
    required this.items,
  });

  factory SayTheWordRound.fromMap(Map<String, dynamic> map) {
    final content = map['content'] as Map<String, dynamic>?;
    final bgImage =
        content?['backgroundImage:']?.toString() ??
        content?['backgroundImage']?.toString();
    final itemsArray = content?['items'] as List<dynamic>? ?? [];

    final List<Map<String, dynamic>> roundItems = [];
    if (itemsArray.isNotEmpty) {
      for (final item in itemsArray.take(3)) {
        if (item is Map<String, dynamic>) {
          final text = item['text']?.toString() ?? '';
          roundItems.add({
            'gameItemId': map['gameItemId'] ?? 0,
            'gameId': map['gameId'] ?? 0,
            'gameLessonId': map['gameLessonId'],
            'name': map['name'],
            'content': {
              'sentence': text,
              'keywords': [text.toLowerCase()],
              'answers': [text, text.toLowerCase()],
              'sample': item['image'],
              'audio': item['audio'],
            },
          });
        }
      }
    } else if (content?['text'] != null) {
      final text = content!['text']?.toString() ?? '';
      roundItems.add({
        'gameItemId': map['gameItemId'] ?? 0,
        'gameId': map['gameId'] ?? 0,
        'gameLessonId': map['gameLessonId'],
        'name': map['name'],
        'content': {
          'sentence': text,
          'keywords': [text.toLowerCase()],
          'answers': [text, text.toLowerCase()],
          'sample': content['image'],
          'audio': content['audio'],
        },
      });
    }

    return SayTheWordRound(
      gameItemId: map['gameItemId'] ?? 0,
      gameId: map['gameId'] ?? 0,
      gameLessonId: map['gameLessonId'],
      name: map['name'],
      backgroundImage: bgImage,
      items: roundItems,
    );
  }
}

class SayTheWordResponse {
  final int pageIndex;
  final int pageSize;
  final int total;
  final List<SayTheWordRound> rounds;

  SayTheWordResponse({
    required this.pageIndex,
    required this.pageSize,
    required this.total,
    required this.rounds,
  });

  /// Legacy getter for compatibility with image preload service
  List<SayTheWordItem> get items {
    final List<SayTheWordItem> list = [];
    for (final round in rounds) {
      for (final item in round.items) {
        final content = item['content'] as Map<String, dynamic>? ?? {};
        list.add(
          SayTheWordItem(
            gameItemId: item['gameItemId'] ?? 0,
            gameId: item['gameId'] ?? 0,
            gameLessonId: item['gameLessonId'],
            name: item['name'],
            content: {
              'text': content['sentence'],
              'image': content['sample'],
              'audio': content['audio'],
            },
          ),
        );
      }
    }
    return list;
  }

  String? get backgroundImage =>
      rounds.isNotEmpty ? rounds.first.backgroundImage : null;

  factory SayTheWordResponse.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>?;
    final listData = data?['listData'] as List<dynamic>? ?? [];

    final List<SayTheWordRound> rounds = [];
    for (final element in listData) {
      if (element is! Map<String, dynamic>) continue;
      final round = SayTheWordRound.fromMap(element);
      if (round.items.isNotEmpty) {
        rounds.add(round);
      }
    }

    return SayTheWordResponse(
      pageIndex: data?['pageIndex'] ?? 1,
      pageSize: data?['pageSize'] ?? 10,
      total: data?['total'] ?? rounds.length,
      rounds: rounds,
    );
  }
}
