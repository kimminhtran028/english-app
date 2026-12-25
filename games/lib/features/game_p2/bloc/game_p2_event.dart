import 'package:equatable/equatable.dart';

abstract class GameP2Event extends Equatable {
  const GameP2Event();

  @override
  List<Object?> get props => [];
}

class LoadGameP2 extends GameP2Event {
  final Map<String, dynamic>? gameData;

  const LoadGameP2({this.gameData});

  @override
  List<Object?> get props => [gameData];
}
