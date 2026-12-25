import 'package:flutter/material.dart';
import 'package:mingo_games/web/net_image.dart';
import '../repository/match_the_picture_repository.dart';
import '../model/match_the_picture_model.dart';
import 'package:mingo_games/utils/preload_progress.dart';

class MatchThePictureImagePreloadService {
	static final MatchThePictureImagePreloadService _instance =
		MatchThePictureImagePreloadService._internal();
	factory MatchThePictureImagePreloadService() => _instance;
	MatchThePictureImagePreloadService._internal();

	final MatchThePictureRepository _repository = MatchThePictureRepository();
	final Set<String> _preloadedImages = {};
	List<WordQuestion> _cachedQuestions = [];
	bool _isPreloading = false;
	bool _hasPreloaded = false;

	bool get hasPreloaded => _hasPreloaded;
	List<WordQuestion> get cachedQuestions => List.unmodifiable(_cachedQuestions);
	Set<String> get preloadedImages => Set.unmodifiable(_preloadedImages);

	Future<void> preloadImages({
		required BuildContext context,
		PreloadProgressCallback? onProgress,
	}) async {
		if (_isPreloading || _hasPreloaded) {
			return;
		}

		_isPreloading = true;
		try {
			final questions = await _repository.fetchQuestions(startRecord: 0, pageSize: 20);
			if (questions.isEmpty) {
				_isPreloading = false;
				return;
			}

			_cachedQuestions = List<WordQuestion>.from(questions)..shuffle();

			final List<Future<void>> preloadTasks = [];
			// Pre-cache answer images for the first batch (up to 20)
			final toPreload = _cachedQuestions.take(20);
			for (final question in toPreload) {
				for (final option in question.answers) {
					final url = option.imagePath;
					if (url.startsWith('http')) {
						preloadTasks.add(
							precacheImage(
								CachedNetworkImageProvider(url),
								context,
							).then((_) {
								_preloadedImages.add(url);
							}).catchError((_) {
								// ignore individual failures
							}),
						);
					}
				}
			}

			await waitWithProgress(preloadTasks, onProgress: onProgress);
			_hasPreloaded = true;
		} catch (_) {
			// ignore preload errors; game can still fetch on demand
		} finally {
			_isPreloading = false;
		}
	}

	void reset() {
		_preloadedImages.clear();
		_cachedQuestions.clear();
		_isPreloading = false;
		_hasPreloaded = false;
	}

	bool isImagePreloaded(String url) {
		return _preloadedImages.contains(url);
	}
}


