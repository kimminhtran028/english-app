import 'package:equatable/equatable.dart';
import 'package:mingo_games/features/find_and_circle/model/find_and_circle_model.dart';

abstract class FindAndCircleEvent extends Equatable {
  const FindAndCircleEvent();

  @override
  List<Object?> get props => <Object?>[];
}

class LoadFindAndCircle extends FindAndCircleEvent {
  const LoadFindAndCircle({this.gameData});

  final Map<String, dynamic>? gameData;

  @override
  List<Object?> get props => <Object?>[gameData];
}

class UpdateSelectedCells extends FindAndCircleEvent {
  const UpdateSelectedCells(this.cells);

  final List<FindAndCircleCell> cells;

  @override
  List<Object?> get props => <Object?>[cells];
}

class SubmitSelectedCells extends FindAndCircleEvent {
  const SubmitSelectedCells();
}

class ResetSelection extends FindAndCircleEvent {
  const ResetSelection();
}

class StartListening extends FindAndCircleEvent {
  const StartListening();
}

class StopListening extends FindAndCircleEvent {
  const StopListening();
}

class NextFindAndCircleItem extends FindAndCircleEvent {
  const NextFindAndCircleItem();
}
