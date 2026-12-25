import 'package:equatable/equatable.dart';

/// Model for a single Look, Listen and Trace game item
class LookListenAndTraceItem extends Equatable {
  const LookListenAndTraceItem({
    required this.text,
    required this.image,
    required this.audio,
    this.targetIndex,
  });

  factory LookListenAndTraceItem.fromJson(Map<String, dynamic> json) {
    return LookListenAndTraceItem(
      text: (json['text'] ?? json['word'] ?? '').toString(),
      image:
          (json['image'] ?? json['sample'] ?? json['imageUrl'] ?? '')
              .toString(),
      audio: (json['audio'] ?? json['audioUrl'] ?? '').toString(),
      targetIndex: _parseTargetIndex(
        json['target_index'] ?? json['targetIndex'] ?? json['trace_index'],
      ),
    );
  }

  static int? _parseTargetIndex(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  final String text;
  final String image;
  final String audio;
  final int? targetIndex;

  bool get isValid => text.isNotEmpty && image.isNotEmpty;

  @override
  List<Object?> get props => <Object?>[text, image, audio, targetIndex];
}

/// Response wrapper for Look, Listen and Trace API
class LookListenAndTraceResponse {
  const LookListenAndTraceResponse({
    required this.pageIndex,
    required this.pageSize,
    required this.total,
    required this.items,
  });

  factory LookListenAndTraceResponse.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic>? data = json['data'] as Map<String, dynamic>?;
    final List<dynamic> listData =
        data?['listData'] as List<dynamic>? ?? <dynamic>[];

    final List<LookListenAndTraceItem> allItems = <LookListenAndTraceItem>[];

    for (final dynamic item in listData) {
      if (item is Map && item['content'] is Map) {
        final Map<String, dynamic> content = Map<String, dynamic>.from(
          item['content'] as Map,
        );

        if (content['items'] is List) {
          final List<dynamic> contentItems = content['items'] as List<dynamic>;
          for (final dynamic contentItem in contentItems) {
            if (contentItem is Map) {
              try {
                final LookListenAndTraceItem parsed =
                    LookListenAndTraceItem.fromJson(
                      Map<String, dynamic>.from(contentItem),
                    );
                if (parsed.isValid) {
                  allItems.add(parsed);
                }
              } catch (_) {
                // Skip invalid items
              }
            }
          }
        }
      }
    }

    return LookListenAndTraceResponse(
      pageIndex: data?['pageIndex'] as int? ?? 1,
      pageSize: data?['pageSize'] as int? ?? 10,
      total: data?['total'] as int? ?? 0,
      items: allItems,
    );
  }

  final int pageIndex;
  final int pageSize;
  final int total;
  final List<LookListenAndTraceItem> items;
}
