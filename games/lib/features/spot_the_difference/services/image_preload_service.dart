import '../repository/spot_the_difference_repository.dart';
import '../model/spot_the_difference_model.dart';

class SpotTheDifferenceImagePreloadService {
	static final SpotTheDifferenceImagePreloadService _instance =
		SpotTheDifferenceImagePreloadService._internal();
	factory SpotTheDifferenceImagePreloadService() => _instance;
	SpotTheDifferenceImagePreloadService._internal();

	final SpotTheDifferenceRepository _repository = SpotTheDifferenceRepository();
	List<WordQuestion> _cachedQuestions = [];
	bool _isPreloading = false;
	bool _hasPreloaded = false;

	bool get hasPreloaded => _hasPreloaded;
	List<WordQuestion> get cachedQuestions => List.unmodifiable(_cachedQuestions);

	Future<void> preloadImages() async {
		if (_isPreloading || _hasPreloaded) return;

		_isPreloading = true;
		try {
			final questions = await _repository.fetchQuestions(startRecord: 0, pageSize: 20);
			if (questions.isEmpty) return;
			_cachedQuestions = List<WordQuestion>.from(questions)..shuffle();
			_hasPreloaded = true;
		} catch (_) {
			// ignore preload errors; game can still fetch on demand
		} finally {
			_isPreloading = false;
		}
	}

	void reset() {
		_cachedQuestions.clear();
		_isPreloading = false;
		_hasPreloaded = false;
	}
}
