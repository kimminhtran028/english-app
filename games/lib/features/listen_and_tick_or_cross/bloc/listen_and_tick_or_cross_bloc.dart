import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mingo_games/utils/sound_service.dart';

import '../model/listen_and_tick_or_cross_model.dart';
import '../repository/listen_and_tick_or_cross_repository.dart';
import '../services/image_preload_service.dart';
import 'listen_and_tick_or_cross_event.dart';
import 'listen_and_tick_or_cross_state.dart';
import 'package:mingo_games/core/logging/logger_service.dart';

class ListenAndTickOrCrossBloc
    extends Bloc<ListenAndTickOrCrossEvent, ListenAndTickOrCrossState> {
  ListenAndTickOrCrossBloc({Map<String, dynamic>? gameData})
    : _gameData = gameData,
      super(ListenAndTickOrCrossInitial()) {
    on<LoadGame>(_onLoadGame);
    on<PlayAudio>(_onPlayAudio);
    on<SubmitAnswer>(_onSubmitAnswer);
    on<NextQuestion>(_onNextQuestion);
    on<RetryQuestion>(_onRetryQuestion);
  }

  final Map<String, dynamic>? _gameData;
  final ListenAndTickOrCrossRepository _repository =
      ListenAndTickOrCrossRepository();
  int _correctAnswers = 0;

  bool get _isMixMode => _gameData != null;

  Future<void> _onLoadGame(
    LoadGame event,
    Emitter<ListenAndTickOrCrossState> emit,
  ) async {
    emit(ListenAndTickOrCrossLoading());

    try {
      List<ListenAndTickOrCrossItem> items;

      final gameData = _gameData;
      if (_isMixMode && gameData != null) {
        final content = gameData['content'] as Map<String, dynamic>?;
        if (content != null) {
          items = [ListenAndTickOrCrossItem.fromJson(gameData)];
        } else {
          items = [];
        }
      } else {
        final preloadService = ListenAndTickOrCrossImagePreloadService();
        if (preloadService.hasPreloaded &&
            preloadService.cachedItems.isNotEmpty) {
          items = List<ListenAndTickOrCrossItem>.from(
            preloadService.cachedItems,
          );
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
        emit(ListenAndTickOrCrossError('No questions available'));
        return;
      }

      emit(ListenAndTickOrCrossLoaded(items: items, currentIndex: 0));
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in listen_and_tick_or_cross_bloc',
      );
      emit(ListenAndTickOrCrossError('Failed to load game: $e'));
    }
  }

  Future<void> _onPlayAudio(
    PlayAudio event,
    Emitter<ListenAndTickOrCrossState> emit,
  ) async {
    if (state is! ListenAndTickOrCrossLoaded) return;
    final currentState = state as ListenAndTickOrCrossLoaded;
    if (currentState.answerStatus != AnswerStatus.none ||
        currentState.isProcessing) {
      return;
    }

    final audioUrl = currentState.currentItem.audio;
    if (audioUrl.isNotEmpty) {
      await SoundService.playUrl(audioUrl);
    }
  }

  Future<void> _onSubmitAnswer(
    SubmitAnswer event,
    Emitter<ListenAndTickOrCrossState> emit,
  ) async {
    if (state is! ListenAndTickOrCrossLoaded) return;
    final currentState = state as ListenAndTickOrCrossLoaded;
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
    } else {
      await SoundService.play('assets/sounds/wrong-answer.mp3');
    }

    if (state is! ListenAndTickOrCrossLoaded) return;

    emit(
      (state as ListenAndTickOrCrossLoaded).copyWith(
        answerStatus: isCorrect ? AnswerStatus.correct : AnswerStatus.wrong,
        isProcessing: false,
      ),
    );

    if (!isCorrect) {
      await Future.delayed(const Duration(milliseconds: 1200));
      if (state is! ListenAndTickOrCrossLoaded) return;
      final retryState = state as ListenAndTickOrCrossLoaded;
      if (retryState.answerStatus != AnswerStatus.wrong) return;

      emit(
        retryState.copyWith(
          answerStatus: AnswerStatus.none,
          setUserAnswerNull: true,
          isProcessing: false,
        ),
      );
    }
  }

  Future<void> _onNextQuestion(
    NextQuestion event,
    Emitter<ListenAndTickOrCrossState> emit,
  ) async {
    if (state is! ListenAndTickOrCrossLoaded) return;
    final currentState = state as ListenAndTickOrCrossLoaded;
    final nextIndex = currentState.currentIndex + 1;

    if (nextIndex >= currentState.items.length) {
      emit(
        ListenAndTickOrCrossCompleted(
          totalQuestions: currentState.items.length,
          correctAnswers: _correctAnswers,
        ),
      );
      return;
    }

    emit(
      ListenAndTickOrCrossLoaded(
        items: currentState.items,
        currentIndex: nextIndex,
      ),
    );
  }

  void _onRetryQuestion(
    RetryQuestion event,
    Emitter<ListenAndTickOrCrossState> emit,
  ) {
    if (state is! ListenAndTickOrCrossLoaded) return;
    final currentState = state as ListenAndTickOrCrossLoaded;
    emit(
      currentState.copyWith(
        answerStatus: AnswerStatus.none,
        setUserAnswerNull: true,
        isProcessing: false,
      ),
    );
  }
}
