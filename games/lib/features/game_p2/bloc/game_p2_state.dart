import 'package:equatable/equatable.dart';

abstract class GameP2State extends Equatable {
  const GameP2State();

  @override
  List<Object?> get props => [];
}

class GameP2Loading extends GameP2State {}

class GameP2Loaded extends GameP2State {
  final Map<String, dynamic>? gameData;
  final List<Map<String, dynamic>> items;
  final String? backgroundImage;

  const GameP2Loaded({
    this.gameData,
    this.items = const [],
    this.backgroundImage,
  });

  @override
  List<Object?> get props => [gameData, items, backgroundImage];
}

class GameP2Error extends GameP2State {
  final String message;

  const GameP2Error(this.message);

  @override
  List<Object?> get props => [message];
}
