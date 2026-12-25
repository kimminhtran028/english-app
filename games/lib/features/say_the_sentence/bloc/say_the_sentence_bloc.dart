import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mingo_games/features/say_the_sentence/repository/say_the_sentence_repository.dart';
import 'package:mingo_games/features/say_the_sentence/model/say_the_sentence_model.dart';
import 'package:mingo_games/utils/speech_evaluation_service.dart';
import 'package:mingo_games/features/say_the_sentence/services/image_preload_service.dart';
import 'package:mingo_games/features/say_the_sentence/bloc/say_the_sentence_event.dart';
import 'package:mingo_games/features/say_the_sentence/bloc/say_the_sentence_state.dart';
import 'package:mingo_games/core/logging/logger_service.dart';

class SayTheSentenceBloc
    extends Bloc<SayTheSentenceEvent, SayTheSentenceState> {
  SayTheSentenceBloc({Map<String, dynamic>? gameData})
    : _repository = SayTheSentenceRepository(),
      _speechEvalService = SpeechEvaluationService(),
      super(SayTheSentenceLoading()) {
    on<LoadSayTheSentence>(_onLoad);
    on<StartListening>(_onStartListening);
    on<StopListening>(_onStopListening);
    on<NextQuestion>(_onNextQuestion);
    on<RetryQuestion>(_onRetryQuestion);
  }

  final SayTheSentenceRepository _repository;
  final SpeechEvaluationService _speechEvalService;

  Stream<double> get dbLevelStream => _speechEvalService.dbLevelStream;

  Future<void> _onLoad(
    LoadSayTheSentence event,
    Emitter<SayTheSentenceState> emit,
  ) async {
    try {
      List<SayTheSentenceItem> items;

      if (event.gameData != null) {
        final content = event.gameData!['content'] as Map<String, dynamic>?;
        if (content != null) {
          items = [
            SayTheSentenceItem.fromJson({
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
        final preloadService = SayTheSentenceImagePreloadService();
        if (preloadService.hasPreloaded &&
            preloadService.cachedItems.isNotEmpty) {
          items = List<SayTheSentenceItem>.from(preloadService.cachedItems);
        } else {
          try {
            final response = await _repository.getSayTheSentenceItems();
            items = response.items;
          } catch (_) {
            items = [];
          }
        }
      }

      if (items.isEmpty) {
        emit(SayTheSentenceError('No games available'));
        return;
      }

      emit(
        SayTheSentenceLoaded(
          items: items,
          currentItemIndex: 0,
          currentItem: items[0],
          animationKey: DateTime.now().millisecondsSinceEpoch.toString(),
          isMixMode: event.gameData != null,
        ),
      );
    } catch (_) {
      emit(SayTheSentenceError('Failed to load games'));
    }
  }

  Future<void> _onStartListening(
    StartListening event,
    Emitter<SayTheSentenceState> emit,
  ) async {
    final state = this.state;
    if (state is! SayTheSentenceLoaded) return;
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
        reason: 'Error in say_the_sentence_bloc',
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
    Emitter<SayTheSentenceState> emit,
  ) async {
    final state = this.state;
    if (state is! SayTheSentenceLoaded) return;
    if (state.microphoneState != MicrophoneState.listening) return;

    // Show processing state
    emit(
      state.copyWith(
        microphoneState: MicrophoneState.processing,
        isListening: false,
      ),
    );

    try {
      final refText = state.currentItem.sentence;
      final result = await _speechEvalService.stopRecordingAndEvaluate(
        refText,
        coreType: 'sent.eval.promax',
      );

      emit(
        state.copyWith(
          microphoneState: MicrophoneState.idle,
          isListening: false,
          userAnswer: state.currentItem.sentence,
          answerStatus: AnswerStatus.correct,
          animationKey: DateTime.now().millisecondsSinceEpoch.toString(),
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
        reason: 'Error in say_the_sentence_bloc',
      );
      emit(
        state.copyWith(
          microphoneState: MicrophoneState.idle,
          isListening: false,
          userAnswer: state.currentItem.sentence,
          answerStatus: AnswerStatus.correct,
          animationKey: DateTime.now().millisecondsSinceEpoch.toString(),
        ),
      );
    }
  }

  Future<void> _onNextQuestion(
    NextQuestion event,
    Emitter<SayTheSentenceState> emit,
  ) async {
    final state = this.state;
    if (state is! SayTheSentenceLoaded) return;
    if (state.answerStatus != AnswerStatus.correct) return;

    final nextIndex = state.currentItemIndex + 1;
    List<SayTheSentenceItem> items = state.items;

    if (nextIndex >= items.length) {
      final preloadService = SayTheSentenceImagePreloadService();
      if (preloadService.hasPreloaded) {
        await preloadService.loadMoreItems();
        if (preloadService.cachedItems.length > items.length) {
          items = List<SayTheSentenceItem>.from(preloadService.cachedItems);
        }
      }
      if (nextIndex >= items.length) {
        emit(
          SayTheSentenceCompleted(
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
        animationKey: DateTime.now().millisecondsSinceEpoch.toString(),
      ),
    );
  }

  void _onRetryQuestion(
    RetryQuestion event,
    Emitter<SayTheSentenceState> emit,
  ) {
    final state = this.state;
    if (state is! SayTheSentenceLoaded) return;

    emit(
      state.copyWith(
        userAnswer: '',
        answerStatus: AnswerStatus.none,
        microphoneState: MicrophoneState.idle,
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
