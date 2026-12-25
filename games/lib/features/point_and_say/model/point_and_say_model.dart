class PointAndSayItem {
  const PointAndSayItem({
    required this.id,
    required this.text,
    required this.question,
    required this.x,
    required this.y,
    this.audio,
  });

  factory PointAndSayItem.fromJson(Map<String, dynamic> json, int index) {
    final _PointAndSayFallbackPoint fallbackPoint =
        _fallbackPoints[index % _fallbackPoints.length];

    return PointAndSayItem(
      id: json['id'] as int? ?? index,
      text: json['text']?.toString() ?? '',
      question: json['question']?.toString() ?? _defaultPrompt(),
      x: _readPosition(_readAxis(json, 'x'), fallback: fallbackPoint.x),
      y: _readPosition(_readAxis(json, 'y'), fallback: fallbackPoint.y),
      audio: json['audio']?.toString(),
    );
  }

  final int id;
  final String text;
  final String question;
  final double x;
  final double y;
  final String? audio;

  static String _defaultPrompt() {
    return 'What is this?';
  }

  static double _readPosition(dynamic raw, {required double fallback}) {
    if (raw is num) return _normalizePosition(raw.toDouble(), fallback);

    final String text = raw?.toString().trim() ?? '';
    final bool isPercent = text.endsWith('%');
    final String normalizedText =
        isPercent ? text.substring(0, text.length - 1) : text;
    final double? parsed = double.tryParse(normalizedText);
    if (parsed == null) return fallback;

    return _normalizePosition(isPercent ? parsed / 100 : parsed, fallback);
  }

  static double _normalizePosition(double value, double fallback) {
    if (value.isNaN || value.isInfinite) return fallback;
    final double normalized = value > 1 ? value / 100 : value;
    return normalized.clamp(0.0, 1.0).toDouble();
  }

  static dynamic _readAxis(Map<String, dynamic> json, String axis) {
    final dynamic direct = json[axis] ?? json[axis == 'x' ? 'left' : 'top'];
    if (direct != null) return direct;

    for (final String key in const <String>[
      'position',
      'point',
      'coordinate',
      'coordinates',
    ]) {
      final dynamic nested = json[key];
      if (nested is Map<String, dynamic>) {
        final dynamic value =
            nested[axis] ?? nested[axis == 'x' ? 'left' : 'top'];
        if (value != null) return value;
      }
    }

    return null;
  }

  static const List<_PointAndSayFallbackPoint> _fallbackPoints =
      <_PointAndSayFallbackPoint>[
        _PointAndSayFallbackPoint(0.20, 0.24),
        _PointAndSayFallbackPoint(0.78, 0.30),
        _PointAndSayFallbackPoint(0.22, 0.78),
        _PointAndSayFallbackPoint(0.80, 0.70),
        _PointAndSayFallbackPoint(0.50, 0.48),
        _PointAndSayFallbackPoint(0.14, 0.56),
        _PointAndSayFallbackPoint(0.88, 0.55),
        _PointAndSayFallbackPoint(0.42, 0.86),
      ];
}

class _PointAndSayFallbackPoint {
  const _PointAndSayFallbackPoint(this.x, this.y);

  final double x;
  final double y;
}

class PointAndSayGameData {
  const PointAndSayGameData({required this.background, required this.items});

  factory PointAndSayGameData.fromGameData(Map<String, dynamic>? gameData) {
    if (gameData == null) {
      return const PointAndSayGameData(
        background: '',
        items: <PointAndSayItem>[],
      );
    }

    // Tự động giải bọc (unwrap) nếu gameData được truyền là full response Map
    Map<String, dynamic> targetMap = gameData;
    if (gameData.containsKey('data')) {
      final dynamic dataField = gameData['data'];
      if (dataField is Map<String, dynamic>) {
        if (dataField.containsKey('listData')) {
          final dynamic listData = dataField['listData'];
          if (listData is List &&
              listData.isNotEmpty &&
              listData.first is Map<String, dynamic>) {
            targetMap = listData.first as Map<String, dynamic>;
          }
        }
      }
    }

    final Map<String, dynamic>? content =
        targetMap['content'] as Map<String, dynamic>?;

    if (content == null) {
      return const PointAndSayGameData(
        background: '',
        items: <PointAndSayItem>[],
      );
    }

    final String background =
        content['background']?.toString() ??
        content['backgroundImage']?.toString() ??
        content['image']?.toString() ??
        '';

    final List<dynamic>? rawItems = content['items'] as List<dynamic>?;
    final List<PointAndSayItem> parsedItems =
        rawItems
            ?.asMap()
            .entries
            .where((entry) => entry.value is Map<String, dynamic>)
            .map(
              (entry) => PointAndSayItem.fromJson(
                entry.value as Map<String, dynamic>,
                entry.key,
              ),
            )
            .where((item) => item.text.isNotEmpty)
            .toList() ??
        <PointAndSayItem>[];

    return PointAndSayGameData(background: background, items: parsedItems);
  }

  final String background;
  final List<PointAndSayItem> items;
}

class PointAndSayResponse {
  final int pageIndex;
  final int pageSize;
  final int total;
  final List<PointAndSayGameData> listGameData;

  const PointAndSayResponse({
    required this.pageIndex,
    required this.pageSize,
    required this.total,
    required this.listGameData,
  });

  factory PointAndSayResponse.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic>? data =
        json['data'] is Map<String, dynamic>
            ? json['data'] as Map<String, dynamic>
            : null;
    final List<dynamic> listData = data?['listData'] as List<dynamic>? ?? [];
    final List<PointAndSayGameData> listGameData = [];

    for (final dynamic entry in listData) {
      if (entry is! Map<String, dynamic>) continue;
      listGameData.add(PointAndSayGameData.fromGameData(entry));
    }

    int? parseInt(dynamic val) {
      if (val == null) return null;
      if (val is int) return val;
      if (val is num) return val.toInt();
      return int.tryParse(val.toString());
    }

    return PointAndSayResponse(
      pageIndex: parseInt(data?['pageIndex']) ?? 1,
      pageSize: parseInt(data?['pageSize']) ?? 20,
      total: parseInt(data?['total']) ?? listGameData.length,
      listGameData: listGameData,
    );
  }
}
