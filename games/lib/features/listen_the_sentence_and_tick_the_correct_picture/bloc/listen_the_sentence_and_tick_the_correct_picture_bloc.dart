import 'package:mingo_games/core/logging/logger_service.dart';
import 'package:mingo_games/utils/sound_service.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../model/listen_the_sentence_and_tick_the_correct_picture_model.dart';
import '../repository/listen_the_sentence_and_tick_the_correct_picture_repository.dart';
import '../services/image_preload_service.dart';
import 'listen_the_sentence_and_tick_the_correct_picture_event.dart';
import 'listen_the_sentence_and_tick_the_correct_picture_state.dart';

class ListenTheSentenceAndTickTheCorrectPictureBloc
    extends
        Bloc<
          ListenTheSentenceAndTickTheCorrectPictureEvent,
          ListenTheSentenceAndTickTheCorrectPictureState
        > {
  final ListenTheSentenceAndTickTheCorrectPictureRepository _repository;
  int _correctAnswers = 0;

  ListenTheSentenceAndTickTheCorrectPictureBloc()
    : _repository = ListenTheSentenceAndTickTheCorrectPictureRepository(),
      super(ListenTheSentenceAndTickTheCorrectPictureLoading()) {
    on<LoadGame>(_onLoadGame);
    on<PlayAudio>(_onPlayAudio);
    on<SubmitAnswer>(_onSubmitAnswer);
    on<NextQuestion>(_onNextQuestion);
    on<RetryQuestion>(_onRetryQuestion);
    on<CongratsOverlayComplete>(_onCongratsOverlayComplete);
  }

  Future<void> _onLoadGame(
    LoadGame event,
    Emitter<ListenTheSentenceAndTickTheCorrectPictureState> emit,
  ) async {
    try {
      List<ListenTheSentenceAndTickTheCorrectPictureItem> items;
      bool isMixMode = false;

      if (event.gameData != null) {
        isMixMode = true;
        final content = event.gameData!['content'] as Map<String, dynamic>?;
        if (content != null) {
          items = [
            ListenTheSentenceAndTickTheCorrectPictureItem.fromJson({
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
            ListenTheSentenceAndTickTheCorrectPictureImagePreloadService();
        if (preloadService.hasPreloaded &&
            preloadService.cachedItems.isNotEmpty) {
          items = List<ListenTheSentenceAndTickTheCorrectPictureItem>.from(
            preloadService.cachedItems,
          );
        } else {
          final response = await _repository.getItems();
          items = response.items;
        }
      }

      if (items.isEmpty) {
        emit(
          ListenTheSentenceAndTickTheCorrectPictureError('No games available'),
        );
        return;
      }

      emit(
        ListenTheSentenceAndTickTheCorrectPictureLoaded(
          items: items,
          currentIndex: 0,
          isMixMode: isMixMode,
        ),
      );
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in ListenTheSentenceAndTickTheCorrectPictureBloc',
      );
      emit(
        ListenTheSentenceAndTickTheCorrectPictureError('Failed to load game'),
      );
    }
  }

  Future<void> _onPlayAudio(
    PlayAudio event,
    Emitter<ListenTheSentenceAndTickTheCorrectPictureState> emit,
  ) async {
    final state = this.state;
    if (state is! ListenTheSentenceAndTickTheCorrectPictureLoaded) return;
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
    Emitter<ListenTheSentenceAndTickTheCorrectPictureState> emit,
  ) async {
    final state = this.state;
    if (state is! ListenTheSentenceAndTickTheCorrectPictureLoaded) return;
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
    Emitter<ListenTheSentenceAndTickTheCorrectPictureState> emit,
  ) async {
    final state = this.state;
    if (state is! ListenTheSentenceAndTickTheCorrectPictureLoaded) return;

    final nextIndex = state.currentIndex + 1;
    var items = state.items;

    if (nextIndex >= items.length) {
      final preloadService =
          ListenTheSentenceAndTickTheCorrectPictureImagePreloadService();
      if (preloadService.hasPreloaded) {
        await preloadService.loadMoreItems();
        if (preloadService.cachedItems.length > items.length) {
          items = List<ListenTheSentenceAndTickTheCorrectPictureItem>.from(
            preloadService.cachedItems,
          );
        }
      }
      if (nextIndex >= items.length) {
        emit(
          ListenTheSentenceAndTickTheCorrectPictureCompleted(
            totalQuestions: items.length,
            correctAnswers: _correctAnswers,
          ),
        );
        return;
      }
    }

    emit(
      ListenTheSentenceAndTickTheCorrectPictureLoaded(
        items: items,
        currentIndex: nextIndex,
        isMixMode: state.isMixMode,
      ),
    );
  }

  void _onRetryQuestion(
    RetryQuestion event,
    Emitter<ListenTheSentenceAndTickTheCorrectPictureState> emit,
  ) {
    final state = this.state;
    if (state is! ListenTheSentenceAndTickTheCorrectPictureLoaded) return;
    emit(
      state.copyWith(answerStatus: AnswerStatus.none, clearSelectedIndex: true),
    );
  }

  Future<void> _onCongratsOverlayComplete(
    CongratsOverlayComplete event,
    Emitter<ListenTheSentenceAndTickTheCorrectPictureState> emit,
  ) async {
    final state = this.state;
    if (state is! ListenTheSentenceAndTickTheCorrectPictureLoaded) return;
    if (state.answerStatus != AnswerStatus.correct) return;

    await Future.delayed(const Duration(milliseconds: 300));

    if (state.isMixMode) {
      emit(
        ListenTheSentenceAndTickTheCorrectPictureCompleted(
          totalQuestions: state.items.length,
          correctAnswers: _correctAnswers,
        ),
      );
    } else {
      add(const NextQuestion());
    }
  }
}
