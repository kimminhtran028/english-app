import 'package:mingo_games/core/logging/logger_service.dart';
import 'package:mingo_games/features/listen_and_circle/bloc/listen_and_circle_event.dart';
import 'package:mingo_games/features/listen_and_circle/bloc/listen_and_circle_state.dart';
import 'package:mingo_games/features/listen_and_circle/mix/listen_and_circle_mix_adapter.dart';
import 'package:mingo_games/features/listen_and_circle/model/listen_and_circle_model.dart';
import 'package:mingo_games/features/listen_and_circle/repository/listen_and_circle_repository.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class ListenAndCircleBloc
    extends Bloc<ListenAndCircleEvent, ListenAndCircleState> {
  ListenAndCircleBloc({ListenAndCircleRepository? repository})
    : _repository = repository ?? ListenAndCircleRepository(),
      super(const ListenAndCircleLoading()) {
    on<LoadListenAndCircle>(_onLoad);
    on<SelectListenAndCircleOption>(_onSelectOption);
    on<ResetListenAndCircleSelection>(_onResetSelection);
    on<NextListenAndCircleItem>(_onNextItem);
  }

  final ListenAndCircleRepository _repository;

  Future<void> _onLoad(
    LoadListenAndCircle event,
    Emitter<ListenAndCircleState> emit,
  ) async {
    emit(const ListenAndCircleLoading());
    try {
      final List<ListenAndCircleItem> items;
      if (event.gameData != null) {
        final List<ListenAndCircleItem> parsedItems =
            parseListenAndCircleItemsFromGameData(event.gameData!);
        items =
            parsedItems.isNotEmpty
                ? parsedItems
                : ListenAndCircleMixAdapter(
                  gameData: event.gameData,
                ).parseQuestions();
      } else {
        final ListenAndCircleResponse response =
            await _repository.getListenAndCircleItems();
        items = response.items;
      }

      if (items.isEmpty) {
        emit(const ListenAndCircleError('No listen and circle items'));
        return;
      }

      emit(
        ListenAndCircleLoaded(
          items: items,
          currentItemIndex: 0,
          currentItem: items.first,
          isMixMode: event.gameData != null,
        ),
      );
    } catch (error, stack) {
      LoggerService.instance.logError(
        error,
        stack,
        reason: 'Error in listen_and_circle_bloc',
      );
      emit(ListenAndCircleError('Failed to load game: $error'));
    }
  }

  void _onSelectOption(
    SelectListenAndCircleOption event,
    Emitter<ListenAndCircleState> emit,
  ) {
    final ListenAndCircleState currentState = state;
    if (currentState is! ListenAndCircleLoaded || !currentState.canSelect) {
      return;
    }
    if (event.index < 0 ||
        event.index >= currentState.currentItem.options.length) {
      return;
    }

    final bool isCorrect = currentState.currentItem.isCorrect(event.index);
    emit(
      currentState.copyWith(
        selectedIndex: event.index,
        answerStatus:
            isCorrect
                ? ListenAndCircleAnswerStatus.correct
                : ListenAndCircleAnswerStatus.wrong,
        correctAnswers:
            isCorrect
                ? currentState.correctAnswers + 1
                : currentState.correctAnswers,
      ),
    );
  }

  void _onResetSelection(
    ResetListenAndCircleSelection event,
    Emitter<ListenAndCircleState> emit,
  ) {
    final ListenAndCircleState currentState = state;
    if (currentState is! ListenAndCircleLoaded) return;
    emit(
      currentState.copyWith(
        clearSelectedIndex: true,
        answerStatus: ListenAndCircleAnswerStatus.selecting,
      ),
    );
  }

  void _onNextItem(
    NextListenAndCircleItem event,
    Emitter<ListenAndCircleState> emit,
  ) {
    final ListenAndCircleState currentState = state;
    if (currentState is! ListenAndCircleLoaded) return;

    final int nextIndex = currentState.currentItemIndex + 1;
    if (nextIndex >= currentState.items.length) {
      emit(
        ListenAndCircleCompleted(
          totalQuestions: currentState.items.length,
          correctAnswers: currentState.correctAnswers,
        ),
      );
      return;
    }

    emit(
      currentState.copyWith(
        currentItemIndex: nextIndex,
        currentItem: currentState.items[nextIndex],
        clearSelectedIndex: true,
        answerStatus: ListenAndCircleAnswerStatus.selecting,
      ),
    );
  }
}
