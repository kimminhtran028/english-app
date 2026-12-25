import 'package:mingo_games/core/services/game_api_service.dart';
import '../model/lets_count_model.dart';

class LetsCountRepository {
  final GameApiService _apiService = GameApiService();
  static const int gameId = 7;

  Future<List<CountQuestion>> fetchQuestions({
    int startRecord = 0,
    int pageSize = 20,
  }) async {
    final raw = await _apiService.fetchGameData(
      gameId: gameId,
      startRecord: startRecord,
      pageSize: pageSize,
    );

    final data = raw['data'];
    if (data is! Map<String, dynamic>) {
      throw Exception('Invalid response format: data missing');
    }

    final listData = data['listData'];
    if (listData is! List) {
      throw Exception('Invalid response format: listData missing');
    }

    final List<CountQuestion> questions = [];
    for (final item in listData) {
      if (item is! Map<String, dynamic>) continue;
      final content = item['content'];
      if (content is! Map<String, dynamic>) continue;

      final question = _parseQuestion(content);
      if (question != null) {
        questions.add(question);
      }
    }

    questions.shuffle();
    return questions;
  }

  CountQuestion? _parseQuestion(Map<String, dynamic> content) {
    final String? imagePath = _extractImagePath(content);
    final int answerIndex =
        content['answer'] is int ? content['answer'] as int : 0;
    final List<AnswerOption> answers = _extractOptions(
      content['options'],
      answerIndex,
    );
    final String? audioUrl = _extractAudioUrl(content);

    if (imagePath == null || imagePath.isEmpty || answers.length < 2) {
      return null;
    }

    final correctAnswer = answers.firstWhere(
      (a) => a.isCorrect,
      orElse: () => answers.first,
    );

    return CountQuestion(
      questionImagePath: imagePath,
      itemCount: correctAnswer.number,
      answers: answers,
      audioUrl: audioUrl,
    );
  }

  String? _extractImagePath(Map<String, dynamic> content) {
    final primary = content['sample'];
    if (primary is String && primary.trim().isNotEmpty) {
      return primary.trim();
    }

    final candidates = ['image', 'imagePath', 'questionImage', 'asset'];
    for (final key in candidates) {
      final value = content[key];
      if (value is String && value.trim().isNotEmpty) {
        return value.trim();
      }
    }
    return null;
  }

  List<AnswerOption> _extractOptions(dynamic options, int answerIndex) {
    if (options is! List) return [];

    final List<AnswerOption> result = [];
    for (int i = 0; i < options.length; i++) {
      final opt = options[i];
      int? number;
      String? audioUrl;

      if (opt is Map<String, dynamic>) {
        final text = opt['text'];
        if (text is int) {
          number = text;
        } else if (text is num) {
          number = text.toInt();
        } else if (text is String) {
          number = int.tryParse(text);
        }
        final audio = opt['audio'];
        if (audio is String && audio.trim().isNotEmpty) {
          audioUrl = audio.trim();
        }
      } else if (opt is int) {
        number = opt;
      } else if (opt is num) {
        number = opt.toInt();
      } else if (opt is String) {
        number = int.tryParse(opt);
      }

      if (number == null) continue;
      result.add(
        AnswerOption(number: number, isCorrect: i == answerIndex, audioUrl: audioUrl),
      );
    }
    return result;
  }

  String? _extractAudioUrl(Map<String, dynamic> content) {
    final candidates = ['audio', 'audioUrl', 'sound', 'voice'];
    for (final key in candidates) {
      final value = content[key];
      if (value is String && value.trim().isNotEmpty) {
        return value.trim();
      }
    }
    return null;
  }
}

