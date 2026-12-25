import 'package:flutter/material.dart';
import 'package:mingo_games/web/net_image.dart';
import '../repository/match_the_shadow_repository.dart';
import '../model/match_the_shadow_model.dart';
import 'package:mingo_games/utils/preload_progress.dart';

class MatchTheShadowImagePreloadService {
	static final MatchTheShadowImagePreloadService _instance =
		MatchTheShadowImagePreloadService._internal();
	factory MatchTheShadowImagePreloadService() => _instance;
	MatchTheShadowImagePreloadService._internal();

	final MatchTheShadowRepository _repository = MatchTheShadowRepository();
	final Set<String> _preloadedImages = {};
	List<WordQuestion> _cachedQuestions = [];
	bool _isPreloading = false;
	bool _hasPreloaded = false;
	int _currentPage = 0;
	static const int _pageSize = 20;
	static const int _preloadQuestionCount = 20;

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
			final questions = await _repository.fetchQuestions(startRecord: 0, pageSize: _pageSize);
			if (questions.isEmpty) {
				_isPreloading = false;
				return;
			}

			_cachedQuestions = List<WordQuestion>.from(questions)..shuffle();
			_currentPage = 1;

			final List<Future<void>> preloadTasks = [];
			final questionsToPreload = _cachedQuestions.take(_preloadQuestionCount).toList();
			for (final question in questionsToPreload) {
				// Preload question image
				if (question.questionImagePath.startsWith('http')) {
					preloadTasks.add(
						precacheImage(
							CachedNetworkImageProvider(question.questionImagePath),
							context,
						).then((_) {
							_preloadedImages.add(question.questionImagePath);
						}).catchError((_) {
							// ignore individual failures
						}),
					);
				}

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

	Future<void> loadMoreQuestions() async {
		if (_isPreloading) {
			return;
		}

		_isPreloading = true;

		try {
			final questions = await _repository.fetchQuestions(
				startRecord: _currentPage * _pageSize,
				pageSize: _pageSize,
			);

			if (questions.isEmpty) {
				_isPreloading = false;
				return;
			}

			final newQuestions = List<WordQuestion>.from(questions)..shuffle();
			_cachedQuestions.addAll(newQuestions);
			_currentPage++;

		} catch (e) {
		} finally {
			_isPreloading = false;
		}
	}

	void reset() {
		_preloadedImages.clear();
		_cachedQuestions.clear();
		_isPreloading = false;
		_hasPreloaded = false;
		_currentPage = 0;
	}

	bool isImagePreloaded(String url) {
		return _preloadedImages.contains(url);
	}
}

