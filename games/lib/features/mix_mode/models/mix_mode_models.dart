import 'package:mingo_games/core/constants/game_constants.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

class MixModeLesson extends Equatable {
  const MixModeLesson({
    required this.lessonId,
    required this.title,
    required this.totalGames,
    required this.segments,
    this.metadata = const <String, dynamic>{},
  });

  factory MixModeLesson.fromJson(
    Map<String, dynamic> json, {
    int? fallbackLessonId,
  }) {
    final Map<String, dynamic> root = _pickRoot(json);
    final int lessonId =
        _parseInt(root['lessonId']) ??
        _parseInt(json['lessonId']) ??
        _parseInt(root['gameLessonId']) ??
        _parseInt(json['gameLessonId']) ??
        _parseInt(_firstItemValue(root, 'gameLessonId')) ??
        _parseInt(_firstItemValue(root, 'lessonId')) ??
        fallbackLessonId ??
        1;
    final String? titleCandidate =
        root['lessonName'] ??
        root['title'] ??
        json['lessonName'] ??
        json['title'];
    final String title = (titleCandidate ?? 'Lesson $lessonId').toString();
    // Luôn lấy đúng thứ tự mảng data từ API, không reorder/filter
    List<dynamic> rawItems = <dynamic>[];
    if (root['data'] is List) {
      rawItems = root['data'] as List<dynamic>;
    } else {
      rawItems = _extractItems(root);
    }
    final List<MixModeGameSegment> segments = <MixModeGameSegment>[];
    for (int i = 0; i < rawItems.length; i++) {
      final dynamic item = rawItems[i];
      if (item is Map<String, dynamic>) {
        segments.add(MixModeGameSegment.fromJson(item, fallbackOrder: i));
      } else if (item is Map) {
        segments.add(
          MixModeGameSegment.fromJson(
            Map<String, dynamic>.from(item.cast<Object?, Object?>()),
            fallbackOrder: i,
          ),
        );
      }
    }
    // Debug log thứ tự segment
    assert(() {
      for (int i = 0; i < segments.length; i++) {
        debugPrint(
          '[MixModeLesson] segment[[0mi]: gameId=${segments[i].metadata['gameId']} gameCode=${segments[i].gameCode}',
        );
      }
      return true;
    }());
    return MixModeLesson(
      lessonId: lessonId,
      title: title,
      totalGames: segments.length,
      segments: segments,
      metadata: root,
    );
  }

  final int lessonId;
  final String title;
  final int totalGames;
  final List<MixModeGameSegment> segments;
  final Map<String, dynamic> metadata;

  bool get hasContent => segments.isNotEmpty;

  @override
  List<Object?> get props => <Object?>[
    lessonId,
    title,
    totalGames,
    segments,
    metadata,
  ];
}

class MixModeGameSegment extends Equatable {
  const MixModeGameSegment({
    required this.id,
    required this.sequenceOrder,
    required this.gameCode,
    required this.payload,
    required this.metadata,
    required this.preloadAssets,
    required this.audioPreset,
    this.title,
    this.instruction,
  });

  factory MixModeGameSegment.fromJson(
    Map<String, dynamic> json, {
    required int fallbackOrder,
  }) {
    final Map<String, dynamic> normalized = Map<String, dynamic>.from(json);
    final Map<String, dynamic> meta = Map<String, dynamic>.from(
      (normalized['meta'] as Map<String, dynamic>?) ?? <String, dynamic>{},
    );
    final dynamic payloadSource =
        normalized['payload'] ??
        normalized['data'] ??
        normalized['content'] ??
        <String, dynamic>{};
    final Map<String, dynamic> payload =
        payloadSource is Map<String, dynamic>
            ? Map<String, dynamic>.from(payloadSource)
            : <String, dynamic>{'raw': payloadSource};

    // Map gameId to gameCode string
    final int? gameId = _parseInt(normalized['gameId']);
    String gameCode =
        (normalized['gameCode'] ??
                normalized['gameType'] ??
                normalized['gameName'] ??
                '')
            .toString();

    // If gameCode is empty but gameId exists, map it
    if (gameCode.isEmpty && gameId != null) {
      gameCode = _mapGameIdToCode(gameId);
    }

    // Fallback to unknown if still empty
    if (gameCode.isEmpty) {
      gameCode = 'unknown';
    }
    final int sequenceOrder =
        _parseInt(normalized['order']) ??
        _parseInt(normalized['sequence']) ??
        fallbackOrder;
    final dynamic idSource =
        normalized['id'] ??
        normalized['gameItemId'] ??
        normalized['gameId'] ??
        '$gameCode-$sequenceOrder';
    final String id = idSource.toString();
    final String? titleCandidate =
        normalized['title'] ??
        normalized['name'] ??
        normalized['gameTitle'] ??
        meta['title'];
    final String? instructionCandidate =
        normalized['instruction'] ??
        normalized['description'] ??
        payload['instruction'];
    final List<String> preloadAssets = _extractPreloadAssets(
      normalized['preload'] ?? meta['preload'],
      normalized['preloadAssets'] ?? payload['preloadAssets'],
      payload,
    );
    final MixModeAudioPreset audioPreset = MixModeAudioPreset.fromJson(
      normalized['audio'] ??
          meta['audio'] ??
          payload['audio'] ??
          <String, dynamic>{},
    );

    return MixModeGameSegment(
      id: id,
      sequenceOrder: sequenceOrder,
      gameCode: gameCode,
      title: titleCandidate?.toString(),
      instruction: instructionCandidate?.toString(),
      payload: payload,
      metadata: normalized,
      preloadAssets: preloadAssets,
      audioPreset: audioPreset,
    );
  }

  final String id;
  final int sequenceOrder;
  final String gameCode;
  final String? title;
  final String? instruction;
  final Map<String, dynamic> payload;
  final Map<String, dynamic> metadata;
  final List<String> preloadAssets;
  final MixModeAudioPreset audioPreset;

  @override
  List<Object?> get props => <Object?>[
    id,
    sequenceOrder,
    gameCode,
    title,
    instruction,
    payload,
    metadata,
    preloadAssets,
    audioPreset,
  ];
}

class MixModeAudioPreset extends Equatable {
  const MixModeAudioPreset({this.bgm, this.correctSfx, this.wrongSfx});

  factory MixModeAudioPreset.fromJson(dynamic json) {
    if (json is Map<String, dynamic>) {
      return MixModeAudioPreset(
        bgm: _asString(json['bgm'] ?? json['bgmUrl'] ?? json['bgm_src']),
        correctSfx: _asString(
          json['correct'] ?? json['correctSfx'] ?? json['correct_src'],
        ),
        wrongSfx: _asString(
          json['wrong'] ?? json['wrongSfx'] ?? json['wrong_src'],
        ),
      );
    }

    if (json is Map) {
      final Map<String, dynamic> converted = Map<String, dynamic>.from(
        json.cast<Object?, Object?>(),
      );
      return MixModeAudioPreset.fromJson(converted);
    }

    return const MixModeAudioPreset();
  }

  final String? bgm;
  final String? correctSfx;
  final String? wrongSfx;

  bool get hasAny =>
      (bgm?.isNotEmpty ?? false) ||
      (correctSfx?.isNotEmpty ?? false) ||
      (wrongSfx?.isNotEmpty ?? false);

  @override
  List<Object?> get props => <Object?>[bgm, correctSfx, wrongSfx];
}

Map<String, dynamic> _pickRoot(Map<String, dynamic> json) {
  if (json['data'] is Map<String, dynamic>) {
    return Map<String, dynamic>.from(json['data'] as Map<String, dynamic>);
  }
  return Map<String, dynamic>.from(json);
}

List<dynamic> _extractItems(Map<String, dynamic> root) {
  final List<dynamic>? directList =
      _coerceList(root['items']) ?? _coerceList(root['gameItems']);
  if (directList != null) {
    return directList;
  }

  final List<String> fallbackKeys = <String>[
    'data',
    'list',
    'gameItemList',
    'gameSequence',
  ];
  for (final String key in fallbackKeys) {
    final List<dynamic>? fallback = _coerceList(root[key]);
    if (fallback != null) {
      return fallback;
    }
  }

  if (root.values.whereType<List<dynamic>>().isNotEmpty) {
    return root.values.whereType<List<dynamic>>().first;
  }

  return <dynamic>[];
}

List<dynamic>? _coerceList(dynamic source) {
  if (source is List<dynamic>) {
    return source;
  }
  return null;
}

dynamic _firstItemValue(Map<String, dynamic> root, String key) {
  final List<dynamic> items = _extractItems(root);
  if (items.isEmpty) return null;
  final dynamic first = items.first;
  if (first is Map<String, dynamic>) return first[key];
  if (first is Map) return first[key];
  return null;
}

List<String> _extractPreloadAssets(
  dynamic primary,
  dynamic secondary,
  Map<String, dynamic> payload,
) {
  final Set<String> assets = <String>{};

  void addFrom(dynamic source) {
    if (source is List) {
      for (final dynamic item in source) {
        final String? value = _asString(item);
        if (value != null && value.isNotEmpty) {
          assets.add(value);
        }
      }
    } else if (source is Map) {
      for (final dynamic entry in source.values) {
        addFrom(entry);
      }
    } else {
      final String? value = _asString(source);
      if (value != null && value.isNotEmpty) {
        assets.add(value);
      }
    }
  }

  addFrom(primary);
  addFrom(secondary);
  addFrom(payload['assets']);
  addFrom(payload['media']);

  return assets.toList(growable: false);
}

/// Map gameId to gameCode string using central registry
String _mapGameIdToCode(int gameId) {
  return GameRegistry.findById(gameId)?.code ?? 'unknown';
}

int? _parseInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is double) return value.toInt();
  return int.tryParse(value.toString());
}

String? _asString(dynamic value) {
  if (value == null) return null;
  if (value is String) return value;
  return value.toString();
}
