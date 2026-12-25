import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mingo_games/features/say_the_word/repository/say_the_word_repository.dart';
import 'package:mingo_games/features/say_the_word/model/say_the_word_model.dart';
import 'say_the_word_event.dart';
import 'say_the_word_state.dart';
import 'package:mingo_games/core/logging/logger_service.dart';

class SayTheWordBloc extends Bloc<SayTheWordEvent, SayTheWordState> {
  final SayTheWordRepository _repository = SayTheWordRepository();

  SayTheWordBloc() : super(SayTheWordLoading()) {
    on<LoadSayTheWord>(_onLoad);
    on<NextSayTheWordRound>(_onNextRound);
  }

  Future<void> _onLoad(
    LoadSayTheWord event,
    Emitter<SayTheWordState> emit,
  ) async {
    try {
      emit(SayTheWordLoading());

      final List<SayTheWordRound> rounds = [];

      // Check if we're in mix mode with gameData
      if (event.gameData != null) {
        final round = SayTheWordRound.fromMap(event.gameData!);
        if (round.items.isNotEmpty) {
          rounds.add(round);
        }
      } else {
        // Standalone mode: fetch from API
        final response = await _repository.getSayTheWordItems();
        rounds.addAll(response.rounds);
      }

      if (rounds.isEmpty) {
        emit(const SayTheWordError('No words available'));
        return;
      }

      emit(
        SayTheWordLoaded(
          gameData: event.gameData,
          rounds: rounds,
          currentRoundIndex: 0,
        ),
      );
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in say_the_word_bloc',
      );
      emit(SayTheWordError('Failed to load game data: ${e.toString()}'));
    }
  }

  void _onNextRound(
    NextSayTheWordRound event,
    Emitter<SayTheWordState> emit,
  ) {
    final state = this.state;
    if (state is! SayTheWordLoaded) return;

    final nextIndex = state.currentRoundIndex + 1;
    if (nextIndex < state.rounds.length) {
      emit(
        SayTheWordLoaded(
          gameData: state.gameData,
          rounds: state.rounds,
          currentRoundIndex: nextIndex,
        ),
      );
    } else {
      emit(const SayTheWordCompleted());
    }
  }
}
