import 'package:equatable/equatable.dart';

abstract class ListenAndCircleEvent extends Equatable {
  const ListenAndCircleEvent();

  @override
  List<Object?> get props => <Object?>[];
}

class LoadListenAndCircle extends ListenAndCircleEvent {
  const LoadListenAndCircle({this.gameData});

  final Map<String, dynamic>? gameData;

  @override
  List<Object?> get props => <Object?>[gameData];
}

class SelectListenAndCircleOption extends ListenAndCircleEvent {
  const SelectListenAndCircleOption(this.index);

  final int index;

  @override
  List<Object?> get props => <Object?>[index];
}

class ResetListenAndCircleSelection extends ListenAndCircleEvent {
  const ResetListenAndCircleSelection();
}

class NextListenAndCircleItem extends ListenAndCircleEvent {
  const NextListenAndCircleItem();
}
