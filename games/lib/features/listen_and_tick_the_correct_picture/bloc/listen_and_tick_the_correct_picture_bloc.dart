import 'package:mingo_games/core/logging/logger_service.dart';
import 'package:mingo_games/utils/sound_service.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../model/listen_and_tick_the_correct_picture_model.dart';
import '../repository/listen_and_tick_the_correct_picture_repository.dart';
import '../services/image_preload_service.dart';
import 'listen_and_tick_the_correct_picture_event.dart';
import 'listen_and_tick_the_correct_picture_state.dart';

class ListenAndTickTheCorrectPictureBloc
    extends
        Bloc<
          ListenAndTickTheCorrectPictureEvent,
          ListenAndTickTheCorrectPictureState
        > {
  final ListenAndTickTheCorrectPictureRepository _repository;
  int _correctAnswers = 0;

  ListenAndTickTheCorrectPictureBloc()
    : _repository = ListenAndTickTheCorrectPictureRepository(),
      super(ListenAndTickTheCorrectPictureLoading()) {
    on<LoadGame>(_onLoadGame);
    on<PlayAudio>(_onPlayAudio);
    on<SubmitAnswer>(_onSubmitAnswer);
    on<NextQuestion>(_onNextQuestion);
    on<RetryQuestion>(_onRetryQuestion);
  }

  Future<void> _onLoadGame(
    LoadGame event,
    Emitter<ListenAndTickTheCorrectPictureState> emit,
  ) async {
    try {
      List<ListenAndTickTheCorrectPictureItem> items;
      bool isMixMode = false;

      if (event.gameData != null) {
        isMixMode = true;
        final content = event.gameData!['content'] as Map<String, dynamic>?;
        if (content != null) {
          items = [
            ListenAndTickTheCorrectPictureItem.fromJson({
              'gameItemId': event.gameData!['gameItemId'] ?? 0,
              'gameId': event.gameData!['gameId'] ?? 0,
              'content': content,
            }),
          ];
        } else {
          items = [];
        }
      } else {
        final preloadService =
            ListenAndTickTheCorrectPictureImagePreloadService();
        if (preloadService.hasPreloaded &&
            preloadService.cachedItems.isNotEmpty) {
          items = List<ListenAndTickTheCorrectPictureItem>.from(
            preloadService.cachedItems,
          );
        } else {
          final response = await _repository.getItems();
          items = response.items;
        }
      }

      if (items.isEmpty) {
        emit(ListenAndTickTheCorrectPictureError('No games available'));
        return;
      }

      emit(
        ListenAndTickTheCorrectPictureLoaded(
          items: items,
          currentIndex: 0,
          isMixMode: isMixMode,
        ),
      );
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in ListenAndTickTheCorrectPictureBloc',
      );
      emit(ListenAndTickTheCorrectPictureError('Failed to load game'));
    }
  }

  Future<void> _onPlayAudio(
    PlayAudio event,
    Emitter<ListenAndTickTheCorrectPictureState> emit,
  ) async {
    final state = this.state;
    if (state is! ListenAndTickTheCorrectPictureLoaded) return;
    if (state.answerStatus != AnswerStatus.none) return;

    final audioUrl = state.currentItem.audio;
    if (audioUrl.isNotEmpty) {
      await SoundService.playUrlAndWait(
        audioUrl,
        timeout: const Duration(seconds: 15),
      );
    }
  }

  Future<void> _onSubmitAnswer(
    SubmitAnswer event,
    Emitter<ListenAndTickTheCorrectPictureState> emit,
  ) async {
    final state = this.state;
    if (state is! ListenAndTickTheCorrectPictureLoaded) return;
    if (state.answerStatus != AnswerStatus.none) return;

    final isCorrect = event.selectedIndex == state.currentItem.answer;
    if (isCorrect) _correctAnswers++;

    emit(
      state.copyWith(
        selectedIndex: event.selectedIndex,
        answerStatus: isCorrect ? AnswerStatus.correct : AnswerStatus.wrong,
      ),
    );
  }

  Future<void> _onNextQuestion(
    NextQuestion event,
    Emitter<ListenAndTickTheCorrectPictureState> emit,
  ) async {
    final state = this.state;
    if (state is! ListenAndTickTheCorrectPictureLoaded) return;

    final nextIndex = state.currentIndex + 1;
    var items = state.items;

    if (nextIndex >= items.length) {
      final preloadService =
          ListenAndTickTheCorrectPictureImagePreloadService();
      if (preloadService.hasPreloaded) {
        await preloadService.loadMoreItems();
        if (preloadService.cachedItems.length > items.length) {
          items = List<ListenAndTickTheCorrectPictureItem>.from(
            preloadService.cachedItems,
          );
        }
      }
      if (nextIndex >= items.length) {
        emit(
          ListenAndTickTheCorrectPictureCompleted(
            totalQuestions: items.length,
            correctAnswers: _correctAnswers,
          ),
        );
        return;
      }
    }

    emit(
      ListenAndTickTheCorrectPictureLoaded(
        items: items,
        currentIndex: nextIndex,
        isMixMode: state.isMixMode,
      ),
    );
  }

  void _onRetryQuestion(
    RetryQuestion event,
    Emitter<ListenAndTickTheCorrectPictureState> emit,
  ) {
    final state = this.state;
    if (state is! ListenAndTickTheCorrectPictureLoaded) return;
    emit(
      state.copyWith(answerStatus: AnswerStatus.none, clearSelectedIndex: true),
    );
  }
}
