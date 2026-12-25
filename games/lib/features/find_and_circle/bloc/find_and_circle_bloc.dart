import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mingo_games/core/logging/logger_service.dart';
import 'package:mingo_games/features/find_and_circle/bloc/find_and_circle_event.dart';
import 'package:mingo_games/features/find_and_circle/bloc/find_and_circle_state.dart';
import 'package:mingo_games/features/find_and_circle/mix/find_and_circle_mix_adapter.dart';
import 'package:mingo_games/features/find_and_circle/model/find_and_circle_model.dart';
import 'package:mingo_games/features/find_and_circle/repository/find_and_circle_repository.dart';
import 'package:mingo_games/utils/speech_evaluation_service.dart';

class FindAndCircleBloc extends Bloc<FindAndCircleEvent, FindAndCircleState> {
  FindAndCircleBloc({
    FindAndCircleRepository? repository,
    SpeechEvaluationService? speechEvaluationService,
  }) : _repository = repository ?? FindAndCircleRepository(),
       _speechEvaluationService =
           speechEvaluationService ?? SpeechEvaluationService(),
       super(const FindAndCircleLoading()) {
    on<LoadFindAndCircle>(_onLoad);
    on<UpdateSelectedCells>(_onUpdateSelectedCells);
    on<SubmitSelectedCells>(_onSubmitSelectedCells);
    on<ResetSelection>(_onResetSelection);
    on<StartListening>(_onStartListening);
    on<StopListening>(_onStopListening);
    on<NextFindAndCircleItem>(_onNextItem);
  }

  final FindAndCircleRepository _repository;
  final SpeechEvaluationService _speechEvaluationService;

  Stream<double> get dbLevelStream => _speechEvaluationService.dbLevelStream;

  Future<void> _onLoad(
    LoadFindAndCircle event,
    Emitter<FindAndCircleState> emit,
  ) async {
    emit(const FindAndCircleLoading());
    try {
      final List<FindAndCircleItem> items;
      if (event.gameData != null) {
        final List<FindAndCircleItem> parsedItems = parseItemsFromGameData(
          event.gameData!,
        );
        items =
            parsedItems.isNotEmpty
                ? parsedItems
                : FindAndCircleMixAdapter(
                  gameData: event.gameData,
                ).parseQuestions();
      } else {
        final FindAndCircleResponse response =
            await _repository.getFindAndCircleItems();
        items = response.items;
      }

      if (items.isEmpty) {
        emit(const FindAndCircleError('No puzzles available'));
        return;
      }

      emit(
        FindAndCircleLoaded(
          items: items,
          currentItemIndex: 0,
          currentItem: items.first,
          isMixMode: event.gameData != null,
        ),
      );
    } catch (error, stack) {
      LoggerService.instance.logError(
        error,
        stack,
        reason: 'Error in find_and_circle_bloc',
      );
      emit(FindAndCircleError('Failed to load game: $error'));
    }
  }

  void _onUpdateSelectedCells(
    UpdateSelectedCells event,
    Emitter<FindAndCircleState> emit,
  ) {
    final FindAndCircleState currentState = state;
    if (currentState is! FindAndCircleLoaded || !currentState.canSelect) {
      return;
    }
    emit(currentState.copyWith(selectedCells: event.cells));
  }

  void _onSubmitSelectedCells(
    SubmitSelectedCells event,
    Emitter<FindAndCircleState> emit,
  ) {
    final FindAndCircleState currentState = state;
    if (currentState is! FindAndCircleLoaded || !currentState.canSelect) {
      return;
    }
    if (currentState.selectedCells.isEmpty) return;

    final bool isCorrect = currentState.currentItem.isSelectionCorrect(
      currentState.selectedCells,
    );
    emit(
      currentState.copyWith(
        answerStatus:
            isCorrect
                ? FindAndCircleAnswerStatus.correct
                : FindAndCircleAnswerStatus.wrong,
      ),
    );
  }

  void _onResetSelection(
    ResetSelection event,
    Emitter<FindAndCircleState> emit,
  ) {
    final FindAndCircleState currentState = state;
    if (currentState is! FindAndCircleLoaded) return;
    emit(
      currentState.copyWith(
        selectedCells: const <FindAndCircleCell>[],
        answerStatus: FindAndCircleAnswerStatus.selecting,
        clearEvaluation: true,
      ),
    );
  }

  Future<void> _onStartListening(
    StartListening event,
    Emitter<FindAndCircleState> emit,
  ) async {
    final FindAndCircleState currentState = state;
    if (currentState is! FindAndCircleLoaded) return;
    if (currentState.answerStatus != FindAndCircleAnswerStatus.correct ||
        currentState.microphoneState != FindAndCircleMicrophoneState.idle) {
      return;
    }

    emit(
      currentState.copyWith(
        microphoneState: FindAndCircleMicrophoneState.listening,
      ),
    );

    try {
      await _speechEvaluationService.startRecording();
    } catch (error, stack) {
      LoggerService.instance.logError(
        error,
        stack,
        reason: 'Error starting find_and_circle recording',
      );
      final FindAndCircleState latestState = state;
      if (latestState is FindAndCircleLoaded) {
        emit(
          latestState.copyWith(
            microphoneState: FindAndCircleMicrophoneState.idle,
          ),
        );
      }
    }
  }

  Future<void> _onStopListening(
    StopListening event,
    Emitter<FindAndCircleState> emit,
  ) async {
    final FindAndCircleState currentState = state;
    if (currentState is! FindAndCircleLoaded ||
        currentState.microphoneState !=
            FindAndCircleMicrophoneState.listening) {
      return;
    }

    emit(
      currentState.copyWith(
        microphoneState: FindAndCircleMicrophoneState.processing,
      ),
    );

    try {
      final SpeechEvalResult result = await _speechEvaluationService
          .stopRecordingAndEvaluate(
            currentState.currentItem.word,
            coreType: 'word.eval.promax',
          );
      final FindAndCircleState latestState = state;
      if (latestState is! FindAndCircleLoaded) return;
      emit(
        latestState.copyWith(
          microphoneState: FindAndCircleMicrophoneState.idle,
          userAnswer: latestState.currentItem.word,
          evaluationResult: result.detailedResult,
          overallScore: result.score,
          pronunciationScore: result.pronunciationScore,
          fluencyScore: result.fluencyScore,
          integrityScore: result.integrityScore,
          rhythmScore: result.rhythmScore,
          audioEvaluationUrl: result.audioUrl,
        ),
      );
    } catch (error, stack) {
      LoggerService.instance.logError(
        error,
        stack,
        reason: 'Error evaluating find_and_circle speech',
      );
      final FindAndCircleState latestState = state;
      if (latestState is FindAndCircleLoaded) {
        emit(
          latestState.copyWith(
            microphoneState: FindAndCircleMicrophoneState.idle,
          ),
        );
      }
    }
  }

  void _onNextItem(
    NextFindAndCircleItem event,
    Emitter<FindAndCircleState> emit,
  ) {
    final FindAndCircleState currentState = state;
    if (currentState is! FindAndCircleLoaded) return;

    final int nextIndex = currentState.currentItemIndex + 1;
    if (nextIndex >= currentState.items.length) {
      emit(
        FindAndCircleCompleted(
          totalQuestions: currentState.items.length,
          correctAnswers: currentState.items.length,
        ),
      );
      return;
    }

    emit(
      currentState.copyWith(
        currentItemIndex: nextIndex,
        currentItem: currentState.items[nextIndex],
        selectedCells: const <FindAndCircleCell>[],
        answerStatus: FindAndCircleAnswerStatus.selecting,
        microphoneState: FindAndCircleMicrophoneState.idle,
        userAnswer: '',
        clearEvaluation: true,
      ),
    );
  }

  @override
  Future<void> close() async {
    await _speechEvaluationService.dispose();
    return super.close();
  }
}
