import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mingo_games/core/logging/logger_service.dart';
import 'package:mingo_games/features/write_and_spell_the_letter/bloc/write_and_spell_event.dart';
import 'package:mingo_games/features/write_and_spell_the_letter/bloc/write_and_spell_state.dart';
import 'package:mingo_games/features/write_and_spell_the_letter/model/write_and_spell_item.dart';
import 'package:mingo_games/features/write_and_spell_the_letter/repository/write_and_spell_repository.dart';
import 'package:mingo_games/utils/speech_evaluation_service.dart';

class WriteAndSpellBloc
    extends Bloc<WriteAndSpellEvent, WriteAndSpellState> {
  WriteAndSpellBloc()
      : _repository = WriteAndSpellRepository(),
        _speechEvalService = SpeechEvaluationService(),
        super(WriteAndSpellLoading()) {
    on<LoadWriteAndSpell>(_onLoad);
    on<TracingCompleted>(_onTracingCompleted);
    on<WasStartListening>(_onStartListening);
    on<WasStopListening>(_onStopListening);
    on<WasRetryListening>(_onRetryListening);
    on<AdvanceToNextItem>(_onAdvanceToNextItem);
  }

  final WriteAndSpellRepository _repository;
  final SpeechEvaluationService _speechEvalService;

  Stream<double> get dbLevelStream => _speechEvalService.dbLevelStream;

  // ── Load ──────────────────────────────────────────────────────────────────

  Future<void> _onLoad(
    LoadWriteAndSpell event,
    Emitter<WriteAndSpellState> emit,
  ) async {
    try {
      List<WriteAndSpellItem> items;

      if (event.gameData != null) {
        items = _repository.parseFromGameData(event.gameData!);
      } else {
        items = await _repository.getItems();
      }

      if (items.isEmpty) {
        emit(WriteAndSpellError('No items available'));
        return;
      }

      emit(
        WriteAndSpellLoaded(
          items: items,
          currentIndex: 0,
          phase: GamePhase.tracing,
          isMixMode: event.gameData != null,
          animationKey: DateTime.now().millisecondsSinceEpoch.toString(),
        ),
      );
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in WriteAndSpellBloc._onLoad',
      );
      emit(WriteAndSpellError('Failed to load game data'));
    }
  }

  // ── Phase 1 → Phase 2 ────────────────────────────────────────────────────

  void _onTracingCompleted(
    TracingCompleted event,
    Emitter<WriteAndSpellState> emit,
  ) {
    final state = this.state;
    if (state is! WriteAndSpellLoaded) return;
    if (state.phase != GamePhase.tracing) return;

    emit(
      state.copyWith(
        phase: GamePhase.saying,
        speechResult: SpeechResult.none,
        micState: MicState.idle,
        animationKey: DateTime.now().millisecondsSinceEpoch.toString(),
      ),
    );
  }

  // ── Phase 2: Speech ───────────────────────────────────────────────────────

  Future<void> _onStartListening(
    WasStartListening event,
    Emitter<WriteAndSpellState> emit,
  ) async {
    final state = this.state;
    if (state is! WriteAndSpellLoaded) return;
    if (state.phase != GamePhase.saying) return;
    if (state.micState != MicState.idle) return;
    if (state.speechResult != SpeechResult.none) return;

    try {
      emit(state.copyWith(micState: MicState.listening));
      await _speechEvalService.startRecording();
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in WriteAndSpellBloc._onStartListening',
      );
      emit(state.copyWith(micState: MicState.idle));
    }
  }

  Future<void> _onStopListening(
    WasStopListening event,
    Emitter<WriteAndSpellState> emit,
  ) async {
    final state = this.state;
    if (state is! WriteAndSpellLoaded) return;
    if (state.micState != MicState.listening) return;

    emit(state.copyWith(micState: MicState.processing));

    try {
      // Evaluate against just the letter (e.g. "M")
      final refText = state.currentItem.spokenTarget;
      final result = await _speechEvalService.stopRecordingAndEvaluate(
        refText,
        coreType: 'sent.eval.promax',
      );

      emit(
        state.copyWith(
          micState: MicState.idle,
          speechResult: SpeechResult.correct,
          evaluationResult: result.detailedResult,
          overallScore: result.score,
          pronunciationScore: result.pronunciationScore,
          fluencyScore: result.fluencyScore,
          integrityScore: result.integrityScore,
          rhythmScore: result.rhythmScore,
          audioEvaluationUrl: result.audioUrl,
          animationKey: DateTime.now().millisecondsSinceEpoch.toString(),
        ),
      );
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in WriteAndSpellBloc._onStopListening',
      );
      // On evaluation error → treat as correct to not block progress
      emit(
        state.copyWith(
          micState: MicState.idle,
          speechResult: SpeechResult.correct,
          animationKey: DateTime.now().millisecondsSinceEpoch.toString(),
        ),
      );
    }
  }

  void _onRetryListening(
    WasRetryListening event,
    Emitter<WriteAndSpellState> emit,
  ) {
    final state = this.state;
    if (state is! WriteAndSpellLoaded) return;

    emit(
      state.copyWith(
        micState: MicState.idle,
        speechResult: SpeechResult.none,
        evaluationResult: null,
        overallScore: null,
        pronunciationScore: null,
        fluencyScore: null,
        integrityScore: null,
        rhythmScore: null,
        audioEvaluationUrl: null,
        animationKey: DateTime.now().millisecondsSinceEpoch.toString(),
      ),
    );
  }

  // ── Next item ─────────────────────────────────────────────────────────────

  void _onAdvanceToNextItem(
    AdvanceToNextItem event,
    Emitter<WriteAndSpellState> emit,
  ) {
    final state = this.state;
    if (state is! WriteAndSpellLoaded) return;

    final nextIndex = state.currentIndex + 1;
    if (nextIndex >= state.items.length) {
      emit(WriteAndSpellCompleted(totalItems: state.items.length));
      return;
    }

    emit(
      state.copyWith(
        currentIndex: nextIndex,
        phase: GamePhase.tracing,
        micState: MicState.idle,
        speechResult: SpeechResult.none,
        evaluationResult: null,
        overallScore: null,
        pronunciationScore: null,
        fluencyScore: null,
        integrityScore: null,
        rhythmScore: null,
        audioEvaluationUrl: null,
        animationKey: DateTime.now().millisecondsSinceEpoch.toString(),
      ),
    );
  }

  @override
  Future<void> close() {
    _speechEvalService.dispose();
    return super.close();
  }
}
