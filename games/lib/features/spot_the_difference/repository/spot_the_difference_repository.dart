import 'package:mingo_games/core/services/game_api_service.dart';
import 'package:mingo_games/features/spot_the_difference/model/spot_the_difference_model.dart';

class SpotTheDifferenceRepository {
	final GameApiService _apiService = GameApiService();
	static const int gameId = 2;

	SpotTheDifferenceRepository();

	Future<List<WordQuestion>> fetchQuestions({int startRecord = 0, int pageSize = 20}) async {
		final Map<String, dynamic> raw = await _apiService.fetchGameData(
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

		final List<WordQuestion> questions = [];
		for (final item in listData) {
			if (item is! Map<String, dynamic>) continue;
			final content = item['content'];
			if (content is! Map<String, dynamic>) continue;

			final String word = (content['word'] as String? ?? '').trim();
			if (word.isEmpty) continue;

			final String phonetic = _normalizePhonetic((content['transcription'] ?? '') as String? ?? '');
			final List<dynamic>? options = content['options'] as List<dynamic>?;
			final int? answerIndex = content['answer'] is int ? content['answer'] as int : null;
			final List<dynamic>? shuffledOrder = content['shuffled'] as List<dynamic>?;

			if (options == null || options.isEmpty || answerIndex == null) {
				continue;
			}

			final List<AnswerOption> answerOptions = [];
			for (int i = 0; i < options.length; i++) {
				final opt = options[i];
				String? optText;
				String? optAudio;
				if (opt is Map<String, dynamic>) {
					optText = opt['text'] as String?;
					optAudio = opt['audio'] as String?;
				} else if (opt is String) {
					optText = opt;
				}
				if (optText == null || optText.trim().isEmpty) continue;
				answerOptions.add(
					AnswerOption(
						text: optText.trim(),
						isCorrect: i == answerIndex,
						audio: optAudio,
					),
				);
			}

			if (answerOptions.isEmpty) continue;

			final String? audio = content['audio'] as String?;

			// Apply backend-provided shuffle order if available
			List<AnswerOption> displayOptions = answerOptions;
			if (shuffledOrder != null &&
					shuffledOrder.length == answerOptions.length &&
					shuffledOrder.every((e) => e is int)) {
				displayOptions = shuffledOrder
						.cast<int>()
						.where((i) => i < answerOptions.length)
						.map((i) => answerOptions[i])
						.toList();
			}

			questions.add(
				WordQuestion(
					word: word,
					phonetic: phonetic,
					audio: audio,
					answers: displayOptions,
				),
			);
		}

		questions.shuffle();
		return questions;
	}

	String _normalizePhonetic(String input) {
		return input
			.replaceAll('/', '')
			.replaceAll('[', '')
			.replaceAll(']', '')
			.trim();
	}
}
