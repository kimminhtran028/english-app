import 'package:equatable/equatable.dart';

abstract class SayTheWordEvent extends Equatable {
  const SayTheWordEvent();

  @override
  List<Object?> get props => [];
}

class LoadSayTheWord extends SayTheWordEvent {
  final Map<String, dynamic>? gameData;

  const LoadSayTheWord({this.gameData});

  @override
  List<Object?> get props => [gameData];
}

class NextSayTheWordRound extends SayTheWordEvent {
  const NextSayTheWordRound();

  @override
  List<Object?> get props => [];
}
