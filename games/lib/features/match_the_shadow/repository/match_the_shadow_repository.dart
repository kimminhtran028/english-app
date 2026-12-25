import 'package:mingo_games/core/services/game_api_service.dart';
import 'package:mingo_games/features/match_the_shadow/model/match_the_shadow_model.dart';

class MatchTheShadowRepository {
	final GameApiService _apiService = GameApiService();
	static const int gameId = 5;

	MatchTheShadowRepository();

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

			final String? maybeWord = _extractWord(content);
			final String? questionImage = _extractQuestionImage(content);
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
				String? imagePath;
				String? optAudio;
				if (opt is Map<String, dynamic>) {
					imagePath = opt['image'] as String?;
					optAudio = opt['audio'] as String?;
				} else if (opt is String) {
					imagePath = opt;
				}
				if (imagePath == null || imagePath.trim().isEmpty) continue;
				answerOptions.add(
					AnswerOption(
						imagePath: imagePath,
						isCorrect: i == answerIndex,
						audio: optAudio,
					),
				);
			}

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

			final String word = (maybeWord?.trim().isNotEmpty == true)
					? maybeWord!.trim()
					: (phonetic.isNotEmpty ? phonetic : '');

			if (questionImage == null || questionImage.isEmpty || word.isEmpty) {
				continue;
			}

			questions.add(
				WordQuestion(
					questionImagePath: questionImage,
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

	String? _extractWord(Map<String, dynamic> content) {
		final candidates = [
			'word',
			'keyword',
			'question',
			'text',
			'label',
		];
		for (final key in candidates) {
			final val = content[key];
			if (val is String && val.trim().isNotEmpty) return val;
		}
		return null;
	}

	String? _extractQuestionImage(Map<String, dynamic> content) {
		final candidates = [
			'sample',
			'questionImage',
			'promptImage',
			'image',
			'imageUrl',
			'origin',
			'shadow',
		];
		for (final key in candidates) {
			final val = content[key];
			if (val is String && val.trim().isNotEmpty) return val;
		}
		return null;
	}

	String _normalizePhonetic(String input) {
		return input
			.replaceAll('/', '')
			.replaceAll('[', '')
			.replaceAll(']', '')
			.trim();
	}
}


