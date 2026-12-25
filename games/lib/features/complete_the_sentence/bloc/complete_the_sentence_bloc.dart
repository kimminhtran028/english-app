import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mingo_games/features/complete_the_sentence/repository/complete_the_sentence_repository.dart';
import 'package:mingo_games/features/complete_the_sentence/model/complete_the_sentence_model.dart';
import 'package:mingo_games/utils/speech_evaluation_service.dart';
import 'package:mingo_games/features/complete_the_sentence/services/image_preload_service.dart';
import 'package:mingo_games/features/complete_the_sentence/bloc/complete_the_sentence_event.dart';
import 'package:mingo_games/features/complete_the_sentence/bloc/complete_the_sentence_state.dart';
import 'package:mingo_games/core/logging/logger_service.dart';

class CompleteTheSentenceBloc
    extends Bloc<CompleteTheSentenceEvent, CompleteTheSentenceState> {
  CompleteTheSentenceBloc({Map<String, dynamic>? gameData})
    : _repository = CompleteTheSentenceRepository(),
      _speechEvalService = SpeechEvaluationService(),
      super(CompleteTheSentenceLoading()) {
    on<LoadCompleteTheSentence>(_onLoad);
    on<StartListening>(_onStartListening);
    on<StopListening>(_onStopListening);
    on<NextQuestion>(_onNextQuestion);
    on<RetryQuestion>(_onRetryQuestion);
  }

  final CompleteTheSentenceRepository _repository;
  final SpeechEvaluationService _speechEvalService;

  Stream<double> get dbLevelStream => _speechEvalService.dbLevelStream;

  Future<void> _onLoad(
    LoadCompleteTheSentence event,
    Emitter<CompleteTheSentenceState> emit,
  ) async {
    try {
      List<CompleteTheSentenceItem> items;

      if (event.gameData != null) {
        // Mix mode - parse from gameData
        final content = event.gameData!['content'] as Map<String, dynamic>?;
        if (content != null) {
          items = [
            CompleteTheSentenceItem.fromJson({
              'gameItemId': event.gameData!['gameItemId'] ?? 0,
              'gameId': event.gameData!['gameId'] ?? 0,
              'gameLessonId': event.gameData!['gameLessonId'],
              'name': event.gameData!['name'],
              'content': content,
            }),
          ];
        } else {
          items = [];
        }
      } else {
        final preloadService = CompleteTheSentenceImagePreloadService();
        if (preloadService.hasPreloaded &&
            preloadService.cachedItems.isNotEmpty) {
          items = List<CompleteTheSentenceItem>.from(
            preloadService.cachedItems,
          );
        } else {
          try {
            final response = await _repository.getCompleteTheSentenceItems();
            items = response.items;
          } catch (_) {
            items = [];
          }
        }
      }

      if (items.isEmpty) {
        emit(CompleteTheSentenceError('No games available'));
        return;
      }

      emit(
        CompleteTheSentenceLoaded(
          items: items,
          currentItemIndex: 0,
          currentItem: items[0],
          animationKey: DateTime.now().millisecondsSinceEpoch.toString(),
          isMixMode: event.gameData != null,
        ),
      );
    } catch (_) {
      emit(CompleteTheSentenceError('Failed to load games'));
    }
  }

  Future<void> _onStartListening(
    StartListening event,
    Emitter<CompleteTheSentenceState> emit,
  ) async {
    final state = this.state;
    if (state is! CompleteTheSentenceLoaded) return;
    if (state.microphoneState != MicrophoneState.idle ||
        state.answerStatus != AnswerStatus.none)
      return;

    try {
      emit(
        state.copyWith(
          microphoneState: MicrophoneState.listening,
          isListening: true,
        ),
      );
      await _speechEvalService.startRecording();
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in complete_the_sentence_bloc',
      );
      emit(
        state.copyWith(
          microphoneState: MicrophoneState.idle,
          isListening: false,
        ),
      );
    }
  }

  Future<void> _onStopListening(
    StopListening event,
    Emitter<CompleteTheSentenceState> emit,
  ) async {
    final state = this.state;
    if (state is! CompleteTheSentenceLoaded) return;
    if (state.microphoneState != MicrophoneState.listening) return;

    // Show processing state while evaluating
    emit(
      state.copyWith(
        microphoneState: MicrophoneState.processing,
        isListening: false,
      ),
    );

    try {
      final answers = state.currentItem.answers;
      final refText = answers.isNotEmpty ? answers.first : '';

      if (refText.isEmpty) {
        emit(
          state.copyWith(
            microphoneState: MicrophoneState.idle,
            isListening: false,
            userAnswer: '',
            answerStatus: AnswerStatus.correct,
            animationKey: DateTime.now().millisecondsSinceEpoch.toString(),
          ),
        );
        return;
      }

      final result = await _speechEvalService.stopRecordingAndEvaluate(
        refText,
        coreType: 'word.eval.promax',
      );

      emit(
        state.copyWith(
          microphoneState: MicrophoneState.idle,
          isListening: false,
          userAnswer: refText,
          answerStatus: AnswerStatus.correct,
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
        reason: 'Error in complete_the_sentence_bloc',
      );
      emit(
        state.copyWith(
          microphoneState: MicrophoneState.idle,
          isListening: false,
          userAnswer: '',
          answerStatus: AnswerStatus.correct,
          animationKey: DateTime.now().millisecondsSinceEpoch.toString(),
        ),
      );
    }
  }

  Future<void> _onNextQuestion(
    NextQuestion event,
    Emitter<CompleteTheSentenceState> emit,
  ) async {
    final state = this.state;
    if (state is! CompleteTheSentenceLoaded) return;
    if (state.answerStatus != AnswerStatus.correct) return;

    final nextIndex = state.currentItemIndex + 1;
    List<CompleteTheSentenceItem> items = state.items;

    if (nextIndex >= items.length) {
      final preloadService = CompleteTheSentenceImagePreloadService();
      if (preloadService.hasPreloaded) {
        await preloadService.loadMoreItems();
        if (preloadService.cachedItems.length > items.length) {
          items = List<CompleteTheSentenceItem>.from(
            preloadService.cachedItems,
          );
        }
      }
      if (nextIndex >= items.length) {
        emit(
          CompleteTheSentenceCompleted(
            totalQuestions: items.length,
            correctAnswers: items.length,
          ),
        );
        return;
      }
    }

    emit(
      state.copyWith(
        items: items,
        currentItemIndex: nextIndex,
        currentItem: items[nextIndex],
        userAnswer: '',
        answerStatus: AnswerStatus.none,
        microphoneState: MicrophoneState.idle,
        evaluationResult: [],
        animationKey: DateTime.now().millisecondsSinceEpoch.toString(),
      ),
    );
  }

  void _onRetryQuestion(
    RetryQuestion event,
    Emitter<CompleteTheSentenceState> emit,
  ) {
    final state = this.state;
    if (state is! CompleteTheSentenceLoaded) return;

    emit(
      state.copyWith(
        userAnswer: '',
        answerStatus: AnswerStatus.none,
        microphoneState: MicrophoneState.idle,
        evaluationResult: [],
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
