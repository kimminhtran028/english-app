import 'package:mingo_games/features/say_the_word/model/say_the_word_model.dart';
import 'package:equatable/equatable.dart';

abstract class SayTheWordState extends Equatable {
  const SayTheWordState();

  @override
  List<Object?> get props => [];
}

class SayTheWordLoading extends SayTheWordState {}

class SayTheWordLoaded extends SayTheWordState {
  final Map<String, dynamic>? gameData;
  final List<SayTheWordRound> rounds;
  final int currentRoundIndex;

  const SayTheWordLoaded({
    this.gameData,
    this.rounds = const [],
    this.currentRoundIndex = 0,
  });

  SayTheWordRound? get currentRound =>
      rounds.isNotEmpty && currentRoundIndex < rounds.length
          ? rounds[currentRoundIndex]
          : null;

  List<Map<String, dynamic>> get items =>
      currentRound?.items ?? const [];

  String? get backgroundImage => currentRound?.backgroundImage;

  bool get isLastRound => currentRoundIndex >= rounds.length - 1;

  @override
  List<Object?> get props => [gameData, rounds, currentRoundIndex];
}

class SayTheWordCompleted extends SayTheWordState {
  const SayTheWordCompleted();

  @override
  List<Object?> get props => [];
}

class SayTheWordError extends SayTheWordState {
  final String message;

  const SayTheWordError(this.message);

  @override
  List<Object?> get props => [message];
}
