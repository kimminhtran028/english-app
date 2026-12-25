import 'package:mingo_games/features/point_and_say/repository/point_and_say_repository.dart';
import 'package:mingo_games/core/logging/logger_service.dart';
import 'package:mingo_games/features/point_and_say/bloc/point_and_say_event.dart';
import 'package:mingo_games/features/point_and_say/bloc/point_and_say_state.dart';
import 'package:mingo_games/features/point_and_say/model/point_and_say_model.dart';
import 'package:mingo_games/utils/speech_evaluation_service.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class PointAndSayBloc extends Bloc<PointAndSayEvent, PointAndSayState> {
  PointAndSayBloc({
    Map<String, dynamic>? gameData,
    PointAndSayRepository? repository,
  }) : _gameData = gameData,
       _repository = repository ?? PointAndSayRepository(),
       _speechEvalService = SpeechEvaluationService(),
       super(PointAndSayLoading()) {
    on<LoadPointAndSay>(_onLoad);
    on<OpenPointPrompt>(_onOpenPrompt);
    on<RevealPointAndSayAnswer>(_onRevealAnswer);
    on<StartPointAndSayListening>(_onStartListening);
    on<StopPointAndSayListening>(_onStopListening);
    on<NextPointAndSayItem>(_onNextItem);
    on<RetryPointAndSayItem>(_onRetryItem);
  }

  final Map<String, dynamic>? _gameData;
  final PointAndSayRepository _repository;
  final SpeechEvaluationService _speechEvalService;

  Stream<double> get dbLevelStream => _speechEvalService.dbLevelStream;

  Future<void> _onLoad(
    LoadPointAndSay event,
    Emitter<PointAndSayState> emit,
  ) async {
    emit(PointAndSayLoading());
    try {
      final List<PointAndSayGameData> records;
      if (event.gameData != null || _gameData != null) {
        final single =
            PointAndSayGameData.fromGameData(event.gameData ?? _gameData);
        records = single.items.isNotEmpty ? [single] : <PointAndSayGameData>[];
      } else {
        final PointAndSayResponse response =
            await _repository.getPointAndSayItems();
        records =
            response.listGameData
                .where((data) => data.items.isNotEmpty)
                .toList();
      }

      if (records.isEmpty) {
        emit(PointAndSayError('No point and say items available'));
        return;
      }

      final firstRecord = records.first;
      emit(
        PointAndSayLoaded(
          records: records,
          recordIndex: 0,
          background: firstRecord.background,
          items: firstRecord.items,
          currentIndex: 0,
          currentItem: firstRecord.items.first,
        ),
      );
    } catch (error, stack) {
      LoggerService.instance.logError(
        error,
        stack,
        reason: 'Error loading PointAndSay items',
      );
      emit(PointAndSayError('Failed to load game: $error'));
    }
  }

  void _onOpenPrompt(OpenPointPrompt event, Emitter<PointAndSayState> emit) {
    final state = this.state;
    if (state is! PointAndSayLoaded) return;
    if (state.micState != PointAndSayMicState.idle) return;
    emit(
      state.copyWith(
        isPromptVisible: true,
        isAnswerVisible: false,
        answerStatus: PointAndSayAnswerStatus.none,
        userAnswer: '',
      ),
    );
  }

  void _onRevealAnswer(
    RevealPointAndSayAnswer event,
    Emitter<PointAndSayState> emit,
  ) {
    final state = this.state;
    if (state is! PointAndSayLoaded) return;
    if (!state.isPromptVisible) return;
    emit(state.copyWith(isAnswerVisible: true));
  }

  Future<void> _onStartListening(
    StartPointAndSayListening event,
    Emitter<PointAndSayState> emit,
  ) async {
    final state = this.state;
    if (state is! PointAndSayLoaded) return;
    if (!state.isPromptVisible ||
        state.micState != PointAndSayMicState.idle ||
        state.answerStatus == PointAndSayAnswerStatus.scored) {
      return;
    }

    emit(state.copyWith(micState: PointAndSayMicState.listening));

    try {
      await _speechEvalService.startRecording();
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error starting point_and_say recording',
      );
      emit(
        state.copyWith(
          micState: PointAndSayMicState.idle,
          answerStatus: PointAndSayAnswerStatus.error,
        ),
      );
    }
  }

  Future<void> _onStopListening(
    StopPointAndSayListening event,
    Emitter<PointAndSayState> emit,
  ) async {
    final state = this.state;
    if (state is! PointAndSayLoaded) return;
    if (state.micState != PointAndSayMicState.listening) return;

    emit(state.copyWith(micState: PointAndSayMicState.processing));

    try {
      final SpeechEvalResult result = await _speechEvalService
          .stopRecordingAndEvaluate(
            state.currentItem.text,
            coreType: 'sent.eval.promax',
          );

      emit(
        state.copyWith(
          micState: PointAndSayMicState.idle,
          answerStatus: PointAndSayAnswerStatus.scored,
          userAnswer: state.currentItem.text,
          evaluationResult: result.detailedResult,
          overallScore: result.score,
          pronunciationScore: result.pronunciationScore,
          fluencyScore: result.fluencyScore,
          integrityScore: result.integrityScore,
          rhythmScore: result.rhythmScore,
          audioEvaluationUrl: result.audioUrl,
        ),
      );
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error evaluating point_and_say recording',
      );
      emit(
        state.copyWith(
          micState: PointAndSayMicState.idle,
          answerStatus: PointAndSayAnswerStatus.error,
          userAnswer: '',
        ),
      );
    }
  }

  void _onNextItem(NextPointAndSayItem event, Emitter<PointAndSayState> emit) {
    final state = this.state;
    if (state is! PointAndSayLoaded) return;

    final nextItemIndex = state.currentIndex + 1;
    if (nextItemIndex < state.items.length) {
      emit(
        PointAndSayLoaded(
          records: state.records,
          recordIndex: state.recordIndex,
          background: state.background,
          items: state.items,
          currentIndex: nextItemIndex,
          currentItem: state.items[nextItemIndex],
        ),
      );
      return;
    }

    final nextRecordIndex = state.recordIndex + 1;
    if (nextRecordIndex < state.records.length) {
      final nextRecord = state.records[nextRecordIndex];
      emit(
        PointAndSayLoaded(
          records: state.records,
          recordIndex: nextRecordIndex,
          background: nextRecord.background,
          items: nextRecord.items,
          currentIndex: 0,
          currentItem: nextRecord.items.first,
        ),
      );
      return;
    }

    final totalItems = state.records.fold<int>(
      0,
      (sum, r) => sum + r.items.length,
    );
    emit(
      PointAndSayCompleted(
        totalItems: totalItems > 0 ? totalItems : state.items.length,
      ),
    );
  }

  void _onRetryItem(
    RetryPointAndSayItem event,
    Emitter<PointAndSayState> emit,
  ) {
    final state = this.state;
    if (state is! PointAndSayLoaded) return;
    emit(
      state.copyWith(
        micState: PointAndSayMicState.idle,
        answerStatus: PointAndSayAnswerStatus.none,
        userAnswer: '',
      ),
    );
  }

  @override
  Future<void> close() async {
    await _speechEvalService.dispose();
    return super.close();
  }
}
