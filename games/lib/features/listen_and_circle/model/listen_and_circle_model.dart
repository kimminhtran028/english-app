import 'package:equatable/equatable.dart';

class ListenAndCircleOption extends Equatable {
  const ListenAndCircleOption({required this.text, this.audio});

  factory ListenAndCircleOption.fromJson(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      return ListenAndCircleOption(
        text:
            _readString(raw, const <String>[
              'text',
              'word',
              'letter',
              'value',
              'label',
            ]) ??
            '',
        audio: _readString(raw, const <String>['audio', 'audioUrl']),
      );
    }
    return ListenAndCircleOption(text: raw?.toString().trim() ?? '');
  }

  final String text;
  final String? audio;

  bool get isValid => text.trim().isNotEmpty;

  @override
  List<Object?> get props => <Object?>[text, audio];
}

class ListenAndCircleItem extends Equatable {
  const ListenAndCircleItem({
    required this.gameItemId,
    required this.gameId,
    this.gameLessonId,
    this.name,
    required this.audio,
    required this.options,
    required this.answerIndex,
  });

  factory ListenAndCircleItem.fromContent(
    Map<String, dynamic> content, {
    int gameItemId = 0,
    int gameId = 0,
    int? gameLessonId,
    String? name,
  }) {
    final List<ListenAndCircleOption> options = _parseOptions(content);
    final int answerIndex = _parseAnswerIndex(content, options);

    return ListenAndCircleItem(
      gameItemId: gameItemId,
      gameId: gameId,
      gameLessonId: gameLessonId,
      name: name,
      audio: _readString(content, const <String>['audio', 'audioUrl']) ?? '',
      options: options,
      answerIndex: answerIndex,
    );
  }

  final int gameItemId;
  final int gameId;
  final int? gameLessonId;
  final String? name;
  final String audio;
  final List<ListenAndCircleOption> options;
  final int answerIndex;

  bool get isValid =>
      audio.trim().isNotEmpty &&
      options.length >= 2 &&
      options.every((ListenAndCircleOption option) => option.isValid) &&
      answerIndex >= 0 &&
      answerIndex < options.length;

  bool isCorrect(int selectedIndex) => selectedIndex == answerIndex;

  @override
  List<Object?> get props => <Object?>[
    gameItemId,
    gameId,
    gameLessonId,
    name,
    audio,
    options,
    answerIndex,
  ];
}

class ListenAndCircleResponse extends Equatable {
  const ListenAndCircleResponse({
    required this.pageIndex,
    required this.pageSize,
    required this.total,
    required this.items,
  });

  factory ListenAndCircleResponse.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic>? data =
        json['data'] is Map<String, dynamic>
            ? json['data'] as Map<String, dynamic>
            : null;
    final List<dynamic> listData = data?['listData'] as List<dynamic>? ?? [];
    final List<ListenAndCircleItem> items = <ListenAndCircleItem>[];

    for (final dynamic entry in listData) {
      if (entry is! Map<String, dynamic>) continue;
      items.addAll(parseListenAndCircleItemsFromGameData(entry));
    }

    return ListenAndCircleResponse(
      pageIndex: _parseInt(data?['pageIndex']) ?? 1,
      pageSize: _parseInt(data?['pageSize']) ?? 20,
      total: _parseInt(data?['total']) ?? items.length,
      items: items,
    );
  }

  final int pageIndex;
  final int pageSize;
  final int total;
  final List<ListenAndCircleItem> items;

  @override
  List<Object?> get props => <Object?>[pageIndex, pageSize, total, items];
}

List<ListenAndCircleItem> parseListenAndCircleItemsFromGameData(
  Map<String, dynamic> gameData,
) {
  final int gameItemId = _parseInt(gameData['gameItemId']) ?? 0;
  final int gameId = _parseInt(gameData['gameId']) ?? 0;
  final int? gameLessonId = _parseInt(gameData['gameLessonId']);
  final String? name = gameData['name']?.toString();
  final Map<String, dynamic> content =
      gameData['content'] is Map<String, dynamic>
          ? gameData['content'] as Map<String, dynamic>
          : gameData;

  final List<dynamic>? nestedItems = content['items'] as List<dynamic>?;
  final List<Map<String, dynamic>> rawItems;
  if (nestedItems != null) {
    rawItems = nestedItems.whereType<Map<String, dynamic>>().toList();
  } else {
    rawItems = <Map<String, dynamic>>[content];
  }

  return rawItems
      .map(
        (Map<String, dynamic> item) => ListenAndCircleItem.fromContent(
          item,
          gameItemId: gameItemId,
          gameId: gameId,
          gameLessonId: gameLessonId,
          name: name,
        ),
      )
      .where((ListenAndCircleItem item) => item.isValid)
      .toList(growable: false);
}

List<ListenAndCircleOption> _parseOptions(Map<String, dynamic> content) {
  final dynamic rawOptions =
      content['options'] ?? content['answers'] ?? content['choices'];
  if (rawOptions is! List) return const <ListenAndCircleOption>[];
  return rawOptions
      .map(ListenAndCircleOption.fromJson)
      .where((ListenAndCircleOption option) => option.isValid)
      .take(4)
      .toList(growable: false);
}

int _parseAnswerIndex(
  Map<String, dynamic> content,
  List<ListenAndCircleOption> options,
) {
  final dynamic rawAnswer =
      content['answer'] ??
      content['correctAnswer'] ??
      content['correctIndex'] ??
      content['answerIndex'];
  final int? index = _parseInt(rawAnswer);
  if (index != null) {
    if (index >= 0 && index < options.length) return index;
    if (index > 0 && index <= options.length) return index - 1;
  }

  final String? answerText = _readString(content, const <String>[
    'answer',
    'correctAnswer',
    'correctText',
    'word',
    'target',
  ]);
  if (answerText == null) return -1;
  return options.indexWhere(
    (ListenAndCircleOption option) =>
        option.text.trim().toLowerCase() == answerText.trim().toLowerCase(),
  );
}

String? _readString(Map<String, dynamic> source, List<String> keys) {
  for (final String key in keys) {
    final dynamic value = source[key];
    if (value is String && value.trim().isNotEmpty) {
      return value.trim();
    }
    if (value is num) {
      return value.toString();
    }
  }
  return null;
}

int? _parseInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString());
}
