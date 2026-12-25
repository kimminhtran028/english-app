abstract class ReadAndMatchEvent {}

class LoadReadAndMatch extends ReadAndMatchEvent {
  final Map<String, dynamic>? gameData;
  LoadReadAndMatch({this.gameData});
}

class SwapWords extends ReadAndMatchEvent {
  final int fromDisplayIndex;
  final int toDisplayIndex;
  SwapWords({required this.fromDisplayIndex, required this.toDisplayIndex});
}

class ConfirmMatch extends ReadAndMatchEvent {
  final int rowIndex;
  ConfirmMatch(this.rowIndex);
}

class NextRound extends ReadAndMatchEvent {}
