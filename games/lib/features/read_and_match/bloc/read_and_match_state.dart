import '../model/read_and_match_model.dart';

abstract class ReadAndMatchState {}

class ReadAndMatchInitial extends ReadAndMatchState {}

class ReadAndMatchLoading extends ReadAndMatchState {}

class ReadAndMatchLoaded extends ReadAndMatchState {
  final List<ReadAndMatchItem> gameItems;
  final int currentGameIndex;
  final List<MatchPair> pairs;
  final List<int> shuffledWordIndices;
  final Set<int> matchedPairIndices;
  final bool isProcessing;
  final bool isMixMode;

  ReadAndMatchLoaded({
    required this.gameItems,
    required this.currentGameIndex,
    required this.pairs,
    required this.shuffledWordIndices,
    required this.matchedPairIndices,
    this.isProcessing = false,
    this.isMixMode = false,
  });

  bool get isAllMatched => matchedPairIndices.length == pairs.length;

  ReadAndMatchLoaded copyWith({
    List<ReadAndMatchItem>? gameItems,
    int? currentGameIndex,
    List<MatchPair>? pairs,
    List<int>? shuffledWordIndices,
    Set<int>? matchedPairIndices,
    bool? isProcessing,
    bool? isMixMode,
  }) {
    return ReadAndMatchLoaded(
      gameItems: gameItems ?? this.gameItems,
      currentGameIndex: currentGameIndex ?? this.currentGameIndex,
      pairs: pairs ?? this.pairs,
      shuffledWordIndices: shuffledWordIndices ?? this.shuffledWordIndices,
      matchedPairIndices: matchedPairIndices ?? this.matchedPairIndices,
      isProcessing: isProcessing ?? this.isProcessing,
      isMixMode: isMixMode ?? this.isMixMode,
    );
  }
}

class ReadAndMatchCompleted extends ReadAndMatchState {}

class ReadAndMatchError extends ReadAndMatchState {
  final String message;
  ReadAndMatchError(this.message);
}
