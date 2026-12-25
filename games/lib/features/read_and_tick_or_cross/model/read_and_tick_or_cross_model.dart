class ReadAndTickOrCrossItem {
  final int id;
  final String text;
  final String sample;
  final bool answer;
  final String audio;
  final String? trueAnswer;

  const ReadAndTickOrCrossItem({
    required this.id,
    required this.text,
    required this.sample,
    required this.answer,
    this.audio = '',
    this.trueAnswer,
  });

  factory ReadAndTickOrCrossItem.fromJson(Map<String, dynamic> json, {int id = 0}) {
    final rawTrueAnswer = json['true_answer'];
    return ReadAndTickOrCrossItem(
      id: id,
      text: json['text']?.toString() ?? '',
      sample: json['sample']?.toString() ?? '',
      answer: json['answer'] == true,
      audio: json['audio']?.toString() ?? '',
      trueAnswer: rawTrueAnswer?.toString(),
    );
  }
}

class ReadAndTickOrCrossResponse {
  final List<ReadAndTickOrCrossItem> items;

  ReadAndTickOrCrossResponse({required this.items});

  factory ReadAndTickOrCrossResponse.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>? ?? {};
    final listData = data['listData'] as List<dynamic>? ?? [];
    final items = <ReadAndTickOrCrossItem>[];
    for (final gameItem in listData) {
      final gameItemMap = gameItem as Map<String, dynamic>;
      final gameItemId = gameItemMap['gameItemId'] as int? ?? 0;
      final content = gameItemMap['content'] as Map<String, dynamic>? ?? {};
      final innerItems = content['items'] as List<dynamic>? ?? [];
      for (final item in innerItems) {
        items.add(ReadAndTickOrCrossItem.fromJson(
          item as Map<String, dynamic>,
          id: gameItemId,
        ));
      }
    }
    return ReadAndTickOrCrossResponse(items: items);
  }
}

enum AnswerStatus { none, correct, wrong }
