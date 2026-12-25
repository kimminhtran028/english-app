import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mingo_games/utils/sound_service.dart';
import '../model/read_and_match_model.dart';
import '../repository/read_and_match_repository.dart';
import '../services/image_preload_service.dart';
import 'read_and_match_event.dart';
import 'read_and_match_state.dart';
import 'package:mingo_games/core/logging/logger_service.dart';

class ReadAndMatchBloc extends Bloc<ReadAndMatchEvent, ReadAndMatchState> {
  ReadAndMatchBloc() : super(ReadAndMatchInitial()) {
    on<LoadReadAndMatch>(_onLoad);
    on<SwapWords>(_onSwapWords);
    on<ConfirmMatch>(_onConfirmMatch);
    on<NextRound>(_onNextRound);
  }

  final ReadAndMatchRepository _repository = ReadAndMatchRepository();

  Future<void> _onLoad(
    LoadReadAndMatch event,
    Emitter<ReadAndMatchState> emit,
  ) async {
    emit(ReadAndMatchLoading());

    try {
      List<ReadAndMatchItem> gameItems;

      if (event.gameData != null) {
        final content = event.gameData!['content'] as Map<String, dynamic>?;
        if (content != null) {
          gameItems = [
            ReadAndMatchItem.fromJson({
              'gameItemId': event.gameData!['gameItemId'] ?? 0,
              'gameId': event.gameData!['gameId'] ?? 0,
              'gameLessonId': event.gameData!['gameLessonId'],
              'name': event.gameData!['name'],
              'content': content,
            }),
          ];
        } else {
          gameItems = [];
        }
      } else {
        final preloadService = ReadAndMatchImagePreloadService();
        if (preloadService.hasPreloaded &&
            preloadService.cachedItems.isNotEmpty) {
          gameItems = List<ReadAndMatchItem>.from(preloadService.cachedItems);
        } else {
          try {
            final response = await _repository.getReadAndMatchItems();
            gameItems = response.items;
          } catch (_) {
            gameItems = [];
          }
        }
      }

      if (gameItems.isEmpty) {
        emit(ReadAndMatchError('No games available'));
        return;
      }

      _emitRound(emit, gameItems, 0, isMixMode: event.gameData != null);
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in read_and_match_bloc',
      );
      emit(ReadAndMatchError('Failed to load game: $e'));
    }
  }

  void _emitRound(
    Emitter<ReadAndMatchState> emit,
    List<ReadAndMatchItem> gameItems,
    int gameIndex, {
    bool isMixMode = false,
  }) {
    final pairs = List<MatchPair>.from(gameItems[gameIndex].pairs);
    if (pairs.isEmpty) {
      emit(ReadAndMatchError('No pairs available'));
      return;
    }

    final indices = List<int>.generate(pairs.length, (i) => i);
    indices.shuffle();
    while (pairs.length > 1 && _isIdentity(indices)) {
      indices.shuffle();
    }

    emit(
      ReadAndMatchLoaded(
        gameItems: gameItems,
        currentGameIndex: gameIndex,
        pairs: pairs,
        shuffledWordIndices: indices,
        matchedPairIndices: const {},
        isMixMode: isMixMode,
      ),
    );
  }

  bool _isIdentity(List<int> indices) {
    for (int i = 0; i < indices.length; i++) {
      if (indices[i] != i) return false;
    }
    return true;
  }

  void _onSwapWords(SwapWords event, Emitter<ReadAndMatchState> emit) {
    if (state is! ReadAndMatchLoaded) return;
    final s = state as ReadAndMatchLoaded;
    if (s.isProcessing) return;

    final from = event.fromDisplayIndex;
    final to = event.toDisplayIndex;

    if (from == to) return;

    final fromPairIndex = s.shuffledWordIndices[from];
    final toPairIndex = s.shuffledWordIndices[to];
    if (s.matchedPairIndices.contains(fromPairIndex) ||
        s.matchedPairIndices.contains(toPairIndex)) {
      return;
    }

    final newIndices = List<int>.from(s.shuffledWordIndices);
    newIndices[from] = toPairIndex;
    newIndices[to] = fromPairIndex;

    emit(s.copyWith(shuffledWordIndices: newIndices));
  }

  Future<void> _onConfirmMatch(
    ConfirmMatch event,
    Emitter<ReadAndMatchState> emit,
  ) async {
    if (state is! ReadAndMatchLoaded) return;
    final s = state as ReadAndMatchLoaded;
    if (s.isProcessing) return;

    final row = event.rowIndex;
    final wordPairIndex = s.shuffledWordIndices[row];

    if (s.matchedPairIndices.contains(row)) return;

    if (wordPairIndex == row) {
      // Correct: emit combined.svg immediately, then play sounds
      final newMatched = Set<int>.from(s.matchedPairIndices)..add(row);
      emit(s.copyWith(matchedPairIndices: newMatched, isProcessing: true));

      await SoundService.playAndWait(
        'assets/sounds/correct.mp3',
        timeout: const Duration(milliseconds: 1500),
      );

      final audio = s.pairs[row].audio;
      if (audio != null && audio.isNotEmpty) {
        await SoundService.playUrlAndWait(
          audio,
          timeout: const Duration(seconds: 15),
        );
      }

      if (newMatched.length == s.pairs.length) {
        await Future.delayed(const Duration(milliseconds: 500));
      }

      if (state is! ReadAndMatchLoaded) return;
      emit((state as ReadAndMatchLoaded).copyWith(isProcessing: false));
    } else {
      // Wrong: lock interaction immediately, play wrong
      emit(s.copyWith(isProcessing: true));
      await SoundService.play('assets/sounds/wrong-answer.mp3');
      if (state is! ReadAndMatchLoaded) return;
      emit((state as ReadAndMatchLoaded).copyWith(isProcessing: false));
    }
  }

  Future<void> _onNextRound(
    NextRound event,
    Emitter<ReadAndMatchState> emit,
  ) async {
    if (state is! ReadAndMatchLoaded) return;
    final s = state as ReadAndMatchLoaded;

    final nextIndex = s.currentGameIndex + 1;
    List<ReadAndMatchItem> gameItems = s.gameItems;

    if (nextIndex >= gameItems.length) {
      if (s.isMixMode) {
        emit(ReadAndMatchCompleted());
        return;
      }

      final preloadService = ReadAndMatchImagePreloadService();
      if (preloadService.hasPreloaded) {
        await preloadService.loadMoreItems();
        if (preloadService.cachedItems.length > gameItems.length) {
          gameItems = List<ReadAndMatchItem>.from(preloadService.cachedItems);
        }
      }
      if (nextIndex >= gameItems.length) {
        emit(ReadAndMatchCompleted());
        return;
      }
    }

    _emitRound(emit, gameItems, nextIndex, isMixMode: s.isMixMode);
  }
}
