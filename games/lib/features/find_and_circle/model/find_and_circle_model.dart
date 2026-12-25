import 'package:equatable/equatable.dart';

class FindAndCircleCell extends Equatable {
  const FindAndCircleCell({required this.row, required this.col});

  factory FindAndCircleCell.fromJson(Map<String, dynamic> json) {
    return FindAndCircleCell(
      row: _parseInt(json['row']) ?? -1,
      col: _parseInt(json['col']) ?? -1,
    );
  }

  final int row;
  final int col;

  Map<String, dynamic> toJson() => <String, dynamic>{'row': row, 'col': col};

  bool get isInGrid => row >= 0 && row < 4 && col >= 0 && col < 4;

  @override
  List<Object?> get props => <Object?>[row, col];
}

class FindAndCircleItem extends Equatable {
  const FindAndCircleItem({
    required this.gameItemId,
    required this.gameId,
    this.gameLessonId,
    this.name,
    required this.word,
    required this.text,
    required this.image,
    this.audio,
    required this.grid,
    required this.solutionCells,
  });

  factory FindAndCircleItem.fromContent(
    Map<String, dynamic> content, {
    int gameItemId = 0,
    int gameId = 0,
    int? gameLessonId,
    String? name,
  }) {
    final String word =
        _readString(content, const <String>[
          'word',
          'text',
          'keyword',
          'targetText',
        ]) ??
        '';
    final String text =
        _readString(content, const <String>['text', 'prompt', 'question']) ??
        'Can you find a "$word"?';
    final List<List<String>> grid = _parseGrid(content['grid']);
    final List<FindAndCircleCell> solutionCells = _parseSolutionCells(
      content['solution'],
    );

    return FindAndCircleItem(
      gameItemId: gameItemId,
      gameId: gameId,
      gameLessonId: gameLessonId,
      name: name,
      word: word,
      text: text,
      image: _readString(content, const <String>[
        'image',
        'imageUrl',
        'sample',
        'picture',
      ]),
      audio: _readString(content, const <String>['audio', 'audioUrl']),
      grid: grid,
      solutionCells: solutionCells,
    );
  }

  final int gameItemId;
  final int gameId;
  final int? gameLessonId;
  final String? name;
  final String word;
  final String text;
  final String? image;
  final String? audio;
  final List<List<String>> grid;
  final List<FindAndCircleCell> solutionCells;

  bool get isValid =>
      word.trim().isNotEmpty &&
      grid.length == 4 &&
      grid.every((List<String> row) => row.length == 4) &&
      solutionCells.isNotEmpty &&
      solutionCells.every((FindAndCircleCell cell) => cell.isInGrid) &&
      _cellsAreStraight(solutionCells);

  bool isSelectionCorrect(List<FindAndCircleCell> selectedCells) {
    if (selectedCells.length != solutionCells.length) return false;
    if (!_cellsAreStraight(selectedCells)) return false;
    return _sameOrderedCells(selectedCells, solutionCells) ||
        _sameOrderedCells(selectedCells, solutionCells.reversed.toList());
  }

  static bool _sameOrderedCells(
    List<FindAndCircleCell> left,
    List<FindAndCircleCell> right,
  ) {
    if (left.length != right.length) return false;
    for (var i = 0; i < left.length; i++) {
      if (left[i] != right[i]) return false;
    }
    return true;
  }

  static bool _cellsAreStraight(List<FindAndCircleCell> cells) {
    if (cells.length <= 1) return true;
    final int rowStep = (cells[1].row - cells[0].row).sign;
    final int colStep = (cells[1].col - cells[0].col).sign;
    if (rowStep == 0 && colStep == 0) return false;

    for (var i = 1; i < cells.length; i++) {
      final FindAndCircleCell previous = cells[i - 1];
      final FindAndCircleCell current = cells[i];
      if (current.row - previous.row != rowStep ||
          current.col - previous.col != colStep) {
        return false;
      }
    }

    return rowStep == 0 || colStep == 0 || rowStep.abs() == colStep.abs();
  }

  @override
  List<Object?> get props => <Object?>[
    gameItemId,
    gameId,
    gameLessonId,
    name,
    word,
    text,
    image,
    audio,
    grid,
    solutionCells,
  ];
}

class FindAndCircleResponse extends Equatable {
  const FindAndCircleResponse({
    required this.pageIndex,
    required this.pageSize,
    required this.total,
    required this.items,
  });

  factory FindAndCircleResponse.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic>? data =
        json['data'] is Map<String, dynamic>
            ? json['data'] as Map<String, dynamic>
            : null;
    final List<dynamic> listData = data?['listData'] as List<dynamic>? ?? [];
    final List<FindAndCircleItem> items = <FindAndCircleItem>[];

    for (final dynamic entry in listData) {
      if (entry is! Map<String, dynamic>) continue;
      items.addAll(parseItemsFromGameData(entry));
    }

    return FindAndCircleResponse(
      pageIndex: _parseInt(data?['pageIndex']) ?? 1,
      pageSize: _parseInt(data?['pageSize']) ?? 20,
      total: _parseInt(data?['total']) ?? items.length,
      items: items,
    );
  }

  final int pageIndex;
  final int pageSize;
  final int total;
  final List<FindAndCircleItem> items;

  @override
  List<Object?> get props => <Object?>[pageIndex, pageSize, total, items];
}

List<FindAndCircleItem> parseItemsFromGameData(Map<String, dynamic> gameData) {
  final int gameItemId = _parseInt(gameData['gameItemId']) ?? 0;
  final int gameId = _parseInt(gameData['gameId']) ?? 0;
  final int? gameLessonId = _parseInt(gameData['gameLessonId']);
  final String? name = gameData['name']?.toString();
  final Map<String, dynamic>? content =
      gameData['content'] is Map<String, dynamic>
          ? gameData['content'] as Map<String, dynamic>
          : null;
  if (content == null) return <FindAndCircleItem>[];

  final List<dynamic>? nestedItems = content['items'] as List<dynamic>?;
  final List<Map<String, dynamic>> rawItems;
  if (nestedItems != null) {
    rawItems = nestedItems.whereType<Map<String, dynamic>>().toList();
  } else {
    rawItems = <Map<String, dynamic>>[content];
  }

  return rawItems
      .map(
        (Map<String, dynamic> item) => FindAndCircleItem.fromContent(
          item,
          gameItemId: gameItemId,
          gameId: gameId,
          gameLessonId: gameLessonId,
          name: name,
        ),
      )
      .where((FindAndCircleItem item) => item.isValid)
      .toList(growable: false);
}

List<List<String>> _parseGrid(dynamic rawGrid) {
  if (rawGrid is! List) return const <List<String>>[];
  return rawGrid
      .map<List<String>>((dynamic rawRow) {
        if (rawRow is List) {
          return rawRow
              .map((dynamic cell) => cell.toString().trim())
              .where((String cell) => cell.isNotEmpty)
              .map((String cell) => cell.substring(0, 1))
              .toList(growable: false);
        }
        if (rawRow is Map) {
          final List<String> cells = <String>[];
          for (var i = 0; i < rawRow.length; i++) {
            final dynamic val = rawRow[i.toString()] ?? rawRow[i];
            if (val != null) {
              cells.add(val.toString().trim());
            }
          }
          if (cells.isNotEmpty) {
            return cells
                .where((String cell) => cell.isNotEmpty)
                .map((String cell) => cell.substring(0, 1))
                .toList(growable: false);
          }
        }
        return rawRow
            .toString()
            .split('')
            .where((String cell) => cell.trim().isNotEmpty)
            .toList(growable: false);
      })
      .toList(growable: false);
}

List<FindAndCircleCell> _parseSolutionCells(dynamic rawSolution) {
  if (rawSolution is! Map) return const <FindAndCircleCell>[];
  final List<dynamic>? rawCells = rawSolution['cells'] as List<dynamic>?;
  if (rawCells == null) return const <FindAndCircleCell>[];
  return rawCells
      .where((dynamic cell) => cell is Map)
      .map(
        (dynamic cell) => FindAndCircleCell.fromJson(
          Map<String, dynamic>.from(cell as Map),
        ),
      )
      .toList(growable: false);
}

String? _readString(Map<String, dynamic> source, List<String> keys) {
  for (final String key in keys) {
    final dynamic value = source[key];
    if (value is String && value.trim().isNotEmpty) {
      return value.trim();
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
