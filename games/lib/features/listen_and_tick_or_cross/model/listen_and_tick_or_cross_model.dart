class ListenAndTickOrCrossItem {
  final int id;
  final String audio;
  final String sample;
  final bool answer;

  const ListenAndTickOrCrossItem({
    required this.id,
    required this.audio,
    required this.sample,
    required this.answer,
  });

  factory ListenAndTickOrCrossItem.fromJson(Map<String, dynamic> json) {
    final content = json['content'] as Map<String, dynamic>? ?? json;
    return ListenAndTickOrCrossItem(
      id: json['gameItemId'] ?? 0,
      audio: content['audio']?.toString() ?? '',
      sample: content['sample']?.toString() ?? '',
      answer: content['answer'] == true,
    );
  }
}

class ListenAndTickOrCrossResponse {
  final List<ListenAndTickOrCrossItem> items;

  ListenAndTickOrCrossResponse({required this.items});

  factory ListenAndTickOrCrossResponse.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>? ?? {};
    final listData = data['listData'] as List<dynamic>? ?? [];
    return ListenAndTickOrCrossResponse(
      items: listData
          .map((e) => ListenAndTickOrCrossItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

enum AnswerStatus { none, correct, wrong }
