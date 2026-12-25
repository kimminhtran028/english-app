import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mingo_games/utils/sound_service.dart';

import '../model/read_and_tick_or_cross_model.dart';
import '../repository/read_and_tick_or_cross_repository.dart';
import '../services/image_preload_service.dart';
import 'read_and_tick_or_cross_event.dart';
import 'read_and_tick_or_cross_state.dart';
import 'package:mingo_games/core/logging/logger_service.dart';

class ReadAndTickOrCrossBloc
    extends Bloc<ReadAndTickOrCrossEvent, ReadAndTickOrCrossState> {
  ReadAndTickOrCrossBloc({Map<String, dynamic>? gameData})
    : _gameData = gameData,
      _repository = ReadAndTickOrCrossRepository(),
      super(ReadAndTickOrCrossInitial()) {
    on<LoadGame>(_onLoadGame);
    on<SubmitAnswer>(_onSubmitAnswer);
    on<NextQuestion>(_onNextQuestion);
    on<RetryQuestion>(_onRetryQuestion);
  }

  final Map<String, dynamic>? _gameData;
  final ReadAndTickOrCrossRepository _repository;
  int _correctAnswers = 0;

  bool get _isMixMode => _gameData != null;

  Future<void> _onLoadGame(
    LoadGame event,
    Emitter<ReadAndTickOrCrossState> emit,
  ) async {
    emit(ReadAndTickOrCrossLoading());

    try {
      List<ReadAndTickOrCrossItem> items;

      final gameData = _gameData;
      if (_isMixMode && gameData != null) {
        final gameItemId = gameData['gameItemId'] as int? ?? 0;
        final content = gameData['content'] as Map<String, dynamic>?;
        final innerItems = content?['items'] as List<dynamic>? ?? [];
        items =
            innerItems
                .map(
                  (e) => ReadAndTickOrCrossItem.fromJson(
                    e as Map<String, dynamic>,
                    id: gameItemId,
                  ),
                )
                .toList();
      } else {
        final preloadService = ReadAndTickOrCrossImagePreloadService();
        if (preloadService.hasPreloaded &&
            preloadService.cachedItems.isNotEmpty) {
          items = List<ReadAndTickOrCrossItem>.from(preloadService.cachedItems);
        } else {
          try {
            final response = await _repository.getItems();
            items = response.items;
          } catch (_) {
            items = [];
          }
        }
      }

      if (items.isEmpty) {
        emit(ReadAndTickOrCrossError('No questions available'));
        return;
      }

      emit(ReadAndTickOrCrossLoaded(items: items, currentIndex: 0));
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in read_and_tick_or_cross_bloc',
      );
      emit(ReadAndTickOrCrossError('Failed to load game: $e'));
    }
  }

  Future<void> _onSubmitAnswer(
    SubmitAnswer event,
    Emitter<ReadAndTickOrCrossState> emit,
  ) async {
    if (state is! ReadAndTickOrCrossLoaded) return;
    final currentState = state as ReadAndTickOrCrossLoaded;
    if (currentState.answerStatus != AnswerStatus.none ||
        currentState.isProcessing) {
      return;
    }

    emit(
      currentState.copyWith(userAnswer: event.userAnswer, isProcessing: true),
    );

    final isCorrect = event.userAnswer == currentState.currentItem.answer;

    if (isCorrect) {
      _correctAnswers++;
    }

    if (state is! ReadAndTickOrCrossLoaded) return;

    emit(
      (state as ReadAndTickOrCrossLoaded).copyWith(
        answerStatus: isCorrect ? AnswerStatus.correct : AnswerStatus.wrong,
        isProcessing: false,
      ),
    );

    if (!isCorrect) {
      SoundService.play('assets/sounds/wrong-answer.mp3');
    }
  }

  void _onNextQuestion(
    NextQuestion event,
    Emitter<ReadAndTickOrCrossState> emit,
  ) {
    if (state is! ReadAndTickOrCrossLoaded) return;
    final currentState = state as ReadAndTickOrCrossLoaded;
    final nextIndex = currentState.currentIndex + 1;

    if (nextIndex >= currentState.items.length) {
      emit(
        ReadAndTickOrCrossCompleted(
          totalQuestions: currentState.items.length,
          correctAnswers: _correctAnswers,
        ),
      );
      return;
    }

    emit(
      ReadAndTickOrCrossLoaded(
        items: currentState.items,
        currentIndex: nextIndex,
      ),
    );
  }

  void _onRetryQuestion(
    RetryQuestion event,
    Emitter<ReadAndTickOrCrossState> emit,
  ) {
    if (state is! ReadAndTickOrCrossLoaded) return;
    final currentState = state as ReadAndTickOrCrossLoaded;
    emit(
      currentState.copyWith(
        answerStatus: AnswerStatus.none,
        setUserAnswerNull: true,
        isProcessing: false,
      ),
    );
  }
}
