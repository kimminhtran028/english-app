class GameP2Item {
  final String? image;
  final String? audio;
  final String text;
  final String? text1;
  final String? text2;
  final String? audio1;
  final String? audio2;

  GameP2Item({
    this.image,
    this.audio,
    required this.text,
    this.text1,
    this.text2,
    this.audio1,
    this.audio2,
  });

  factory GameP2Item.fromJson(Map<String, dynamic> json) {
    return GameP2Item(
      image: json['image'] as String?,
      audio: json['audio'] as String?,
      text: json['text'] as String? ?? json['text1'] as String? ?? '',
      text1: json['text1'] as String?,
      text2: json['text2'] as String?,
      audio1: json['audio1'] as String?,
      audio2: json['audio2'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'image': image,
      'audio': audio,
      'text': text,
      'text1': text1,
      'text2': text2,
      'audio1': audio1,
      'audio2': audio2,
    };
  }
}

class GameP2MainItem {
  final int gameItemId;
  final int gameId;
  final int? gameLessonId;
  final String? name;
  final GameP2Item data;

  GameP2MainItem({
    required this.gameItemId,
    required this.gameId,
    this.gameLessonId,
    this.name,
    required this.data,
  });
}

class GameP2Response {
  final int pageIndex;
  final int pageSize;
  final int total;
  final List<GameP2MainItem> items;
  final String? backgroundImage;

  GameP2Response({
    required this.pageIndex,
    required this.pageSize,
    required this.total,
    required this.items,
    this.backgroundImage,
  });

  factory GameP2Response.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>?;
    final listData = data?['listData'] as List<dynamic>? ?? [];

    String? bgImage;
    if (listData.isNotEmpty) {
      final firstItem = listData[0] as Map<String, dynamic>?;
      final content = firstItem?['content'] as Map<String, dynamic>?;
      bgImage = content?['backgroundImage:']?.toString() ??
          content?['backgroundImage']?.toString();
    }

    List<GameP2MainItem> parsedItems = [];
    if (listData.isNotEmpty) {
      final firstItem = listData[0] as Map<String, dynamic>?;
      final content = firstItem?['content'] as Map<String, dynamic>?;
      final itemsArray = content?['items'] as List<dynamic>? ?? [];

      parsedItems = itemsArray.map((item) {
        return GameP2MainItem(
          gameItemId: firstItem?['gameItemId'] ?? 0,
          gameId: firstItem?['gameId'] ?? 0,
          gameLessonId: firstItem?['gameLessonId'],
          name: firstItem?['name'],
          data: GameP2Item.fromJson(item as Map<String, dynamic>),
        );
      }).toList();
    }

    return GameP2Response(
      pageIndex: data?['pageIndex'] ?? 1,
      pageSize: data?['pageSize'] ?? 10,
      total: data?['total'] ?? 0,
      items: parsedItems,
      backgroundImage: bgImage,
    );
  }
}
