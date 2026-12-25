
abstract class WriteAndSpellEvent {}

class LoadWriteAndSpell extends WriteAndSpellEvent {
  final Map<String, dynamic>? gameData;
  LoadWriteAndSpell({this.gameData});
}

/// Phase 1: tracing canvas reported the letter is fully traced.
class TracingCompleted extends WriteAndSpellEvent {}

/// Phase 2 mic events (mirrors SayTheSentence pattern).
class WasStartListening extends WriteAndSpellEvent {}

class WasStopListening extends WriteAndSpellEvent {}

class WasRetryListening extends WriteAndSpellEvent {}

/// Advance to the next item (called after score screen is dismissed).
class AdvanceToNextItem extends WriteAndSpellEvent {}
