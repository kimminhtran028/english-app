import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mingo_games/utils/sound_service.dart';
import '../model/look_listen_write_model.dart';
import '../repository/look_listen_write_repository.dart';
import '../mix/look_listen_write_mix_adapter.dart';
import '../data/look_listen_write_data.dart';
import '../services/image_preload_service.dart';
import 'look_listen_write_event.dart';
import 'look_listen_write_state.dart';
import 'package:mingo_games/core/logging/logger_service.dart';

class LookListenWriteBloc
    extends Bloc<LookListenWriteEvent, LookListenWriteState> {
  LookListenWriteBloc({
    LookListenWriteRepository? repository,
    Map<String, dynamic>? gameData,
  }) : _repository = repository ?? LookListenWriteRepository(),
       _mixAdapter = LookListenWriteMixAdapter(gameData: gameData),
       super(LookListenWriteInitial()) {
    on<LoadLookListenWrite>(_onLoad);
    on<SelectChoice>(_onSelectChoice);
    on<NextQuestion>(_onNextQuestion);
    on<RetryQuestion>(_onRetryQuestion);
  }

  final LookListenWriteRepository _repository;
  final LookListenWriteMixAdapter _mixAdapter;

  bool get _isMixMode => _mixAdapter.isMixMode;

  Future<void> _onLoad(
    LoadLookListenWrite event,
    Emitter<LookListenWriteState> emit,
  ) async {
    emit(LookListenWriteLoading());

    try {
      List<LookListenWriteItem> items;
      debugPrint('[LookListenWriteBloc] _isMixMode: $_isMixMode');
      debugPrint('[LookListenWriteBloc] event.gameData: ${event.gameData}');

      if (_isMixMode) {
        debugPrint('[LookListenWriteBloc] Parsing from mix mode adapter');
        items = _mixAdapter.parseQuestions();
        debugPrint(
          '[LookListenWriteBloc] Parsed ${items.length} items from mix mode',
        );
      } else {
        final preloadService = LookListenWriteImagePreloadService();
        if (preloadService.hasPreloaded &&
            preloadService.cachedItems.isNotEmpty) {
          items = List<LookListenWriteItem>.from(preloadService.cachedItems);
        } else {
          try {
            final response = await _repository.getLookListenWriteItems();
            items = response.items;
          } catch (_) {
            items = [];
          }
        }
      }
      if (items.isEmpty) {
        debugPrint('[LookListenWriteBloc] ERROR: No items parsed!');
        emit(LookListenWriteError('No questions available'));
        return;
      }

      final first = items.first;
      final choices = first.buildChoices(
        pickWrongLetter(
          first.answers,
          uppercase: first.isInputAtSentenceStart,
        ),
      );

      emit(
        LookListenWriteLoaded(
          items: items,
          currentItemIndex: 0,
          currentItem: first,
          choices: choices,
          answerStatus: AnswerStatus.playing,
          correctAnswers: 0,
          animationKey: DateTime.now().millisecondsSinceEpoch.toString(),
        ),
      );
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in look_listen_write_bloc',
      );
      emit(LookListenWriteError(e.toString()));
    }
  }

  Future<void> _onSelectChoice(
    SelectChoice event,
    Emitter<LookListenWriteState> emit,
  ) async {
    final s = state;
    if (s is! LookListenWriteLoaded) return;
    if (s.answerStatus != AnswerStatus.playing) return;

    final letter = event.letter;
    final answersUpper =
        s.currentItem.answers.map((a) => a.trim()).toSet();
    final isCorrect = answersUpper.contains(letter.trim());

    emit(
      s.copyWith(
        selectedChoice: letter,
        answerStatus: isCorrect ? AnswerStatus.correct : AnswerStatus.wrong,
        correctAnswers: isCorrect ? s.correctAnswers + 1 : s.correctAnswers,
        animationKey: DateTime.now().millisecondsSinceEpoch.toString(),
      ),
    );

    if (isCorrect) {
      // Screen handles timing via congrats overlay for both mix and non-mix mode
    } else {
      SoundService.play('assets/sounds/wrong-answer.mp3');
      await Future.delayed(const Duration(seconds: 2));
      if (!isClosed) add(RetryQuestion());
    }
  }

  Future<void> _onNextQuestion(
    NextQuestion event,
    Emitter<LookListenWriteState> emit,
  ) async {
    final s = state;
    if (s is! LookListenWriteLoaded) return;
    if (_isMixMode && s.items.length <= 1) {
      emit(
        LookListenWriteCompleted(
          totalQuestions: s.items.length,
          correctAnswers: s.correctAnswers,
        ),
      );
      return;
    }

    int nextIndex = s.currentItemIndex + 1;
    List<LookListenWriteItem> items = s.items;

    if (nextIndex >= items.length) {
      final preloadService = LookListenWriteImagePreloadService();
      if (preloadService.hasPreloaded) {
        await preloadService.loadMoreItems();
        if (preloadService.cachedItems.length > items.length) {
          items = List<LookListenWriteItem>.from(preloadService.cachedItems);
        }
      }
      if (nextIndex >= items.length) {
        emit(
          LookListenWriteCompleted(
            totalQuestions: items.length,
            correctAnswers: s.correctAnswers,
          ),
        );
        return;
      }
    }

    final nextItem = items[nextIndex];
    final choices = nextItem.buildChoices(
      pickWrongLetter(
        nextItem.answers,
        uppercase: nextItem.isInputAtSentenceStart,
      ),
    );

    emit(
      s.copyWith(
        items: items,
        currentItemIndex: nextIndex,
        currentItem: nextItem,
        choices: choices,
        clearSelectedChoice: true,
        answerStatus: AnswerStatus.playing,
        animationKey: DateTime.now().millisecondsSinceEpoch.toString(),
      ),
    );
  }

  void _onRetryQuestion(
    RetryQuestion event,
    Emitter<LookListenWriteState> emit,
  ) {
    final s = state;
    if (s is! LookListenWriteLoaded) return;

    emit(
      s.copyWith(
        clearSelectedChoice: true,
        answerStatus: AnswerStatus.playing,
        animationKey: DateTime.now().millisecondsSinceEpoch.toString(),
      ),
    );
  }
}
