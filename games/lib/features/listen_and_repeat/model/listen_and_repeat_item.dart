import 'package:equatable/equatable.dart';

/// Model class representing a single flashcard item for Listen and Repeat game
class ListenAndRepeatItem extends Equatable {
  const ListenAndRepeatItem({
    required this.text,
    required this.image,
    this.audio1 = '',
    this.audio2 = '',
    this.text1 = '',
    this.text2 = '',
  });

  factory ListenAndRepeatItem.fromJson(Map<String, dynamic> json) {
    return ListenAndRepeatItem(
      text: (json['text'] ?? json['word'] ?? '').toString(),
      image:
          (json['image'] ?? json['sample'] ?? json['imageUrl'] ?? '')
              .toString(),
      audio1: (json['audio1'] ?? json['audio'] ?? json['audioUrl'] ?? '').toString(),
      audio2: (json['audio2'] ?? '').toString(),
      text1: (json['text1'] ?? '').toString(),
      text2: (json['text2'] ?? '').toString(),
    );
  }

  final String text;
  final String image;
  final String audio1;
  final String audio2;
  final String text1;
  final String text2;

  bool get isValid => (text.isNotEmpty || text1.isNotEmpty || text2.isNotEmpty) && image.isNotEmpty;

  @override
  List<Object?> get props =>
      <Object?>[text, image, audio1, audio2, text1, text2];
}

/// Response wrapper for Listen and Repeat API
class ListenAndRepeatResponse {
  final int pageIndex;
  final int pageSize;
  final int total;
  final List<ListenAndRepeatItem> items;

  const ListenAndRepeatResponse({
    required this.pageIndex,
    required this.pageSize,
    required this.total,
    required this.items,
  });

  factory ListenAndRepeatResponse.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic>? data = json['data'] as Map<String, dynamic>?;
    final List<dynamic> listData =
        data?['listData'] as List<dynamic>? ?? <dynamic>[];

    // Extract items from nested structure: listData[].content.items[]
    final List<ListenAndRepeatItem> allItems = <ListenAndRepeatItem>[];

    for (final dynamic item in listData) {
      if (item is Map && item['content'] is Map) {
        final Map<String, dynamic> content = Map<String, dynamic>.from(
          item['content'] as Map,
        );

        // Extract items array from content
        if (content['items'] is List) {
          final List<dynamic> contentItems = content['items'] as List<dynamic>;
          for (final dynamic contentItem in contentItems) {
            if (contentItem is Map) {
              try {
                final ListenAndRepeatItem parsedItem =
                    ListenAndRepeatItem.fromJson(
                      Map<String, dynamic>.from(contentItem),
                    );
                if (parsedItem.isValid) {
                  allItems.add(parsedItem);
                }
              } catch (e) {
                // Skip invalid items
              }
            }
          }
        }
      }
    }

    return ListenAndRepeatResponse(
      pageIndex: data?['pageIndex'] as int? ?? 1,
      pageSize: data?['pageSize'] as int? ?? 10,
      total: data?['total'] as int? ?? 0,
      items: allItems,
    );
  }
}
