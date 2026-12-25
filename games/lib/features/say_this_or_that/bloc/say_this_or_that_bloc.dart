import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mingo_games/features/say_this_or_that/repository/say_this_or_that_repository.dart';
import 'package:mingo_games/features/say_this_or_that/model/say_this_or_that_model.dart';
import 'package:mingo_games/utils/speech_evaluation_service.dart';
import 'package:mingo_games/features/say_this_or_that/bloc/say_this_or_that_event.dart';
import 'package:mingo_games/features/say_this_or_that/bloc/say_this_or_that_state.dart';
import 'package:mingo_games/core/logging/logger_service.dart';

class SayThisOrThatBloc extends Bloc<SayThisOrThatEvent, SayThisOrThatState> {
  SayThisOrThatBloc({Map<String, dynamic>? gameData})
    : _repository = SayThisOrThatRepository(),
      _speechEvalService = SpeechEvaluationService(),
      super(SayThisOrThatLoading()) {
    on<LoadSayThisOrThat>(_onLoad);
    on<StartListeningSTT>(_onStartListening);
    on<StopListeningSTT>(_onStopListening);
    on<NextQuestionSTT>(_onNextQuestion);
    on<RetryQuestionSTT>(_onRetryQuestion);
  }

  Stream<double> get dbLevelStream => _speechEvalService.dbLevelStream;

  final SayThisOrThatRepository _repository;
  final SpeechEvaluationService _speechEvalService;

  Future<void> _onLoad(
    LoadSayThisOrThat event,
    Emitter<SayThisOrThatState> emit,
  ) async {
    try {
      List<SayThisOrThatItem> items;

      if (event.gameData != null) {
        // Mix mode: the segment metadata is a single `listData` entry.
        final item = SayThisOrThatItem.fromJson(event.gameData!);
        items = item.isValid ? [item] : [];
      } else {
        items = await _repository.getItems();
      }

      if (items.isEmpty) {
        emit(SayThisOrThatError('No games available'));
        return;
      }

      emit(
        SayThisOrThatLoaded(
          items: items,
          currentItemIndex: 0,
          currentItem: items[0],
          animationKey: DateTime.now().millisecondsSinceEpoch.toString(),
          isMixMode: event.gameData != null,
        ),
      );
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in say_this_or_that_bloc',
      );
      emit(SayThisOrThatError('Failed to load games'));
    }
  }

  Future<void> _onStartListening(
    StartListeningSTT event,
    Emitter<SayThisOrThatState> emit,
  ) async {
    final state = this.state;
    if (state is! SayThisOrThatLoaded) return;
    if (state.microphoneState != STTMicrophoneState.idle ||
        state.answerStatus != STTAnswerStatus.none) {
      return;
    }

    try {
      emit(
        state.copyWith(
          microphoneState: STTMicrophoneState.listening,
          isListening: true,
        ),
      );
      await _speechEvalService.startRecording();
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in say_this_or_that_bloc',
      );
      emit(
        state.copyWith(
          microphoneState: STTMicrophoneState.idle,
          isListening: false,
        ),
      );
    }
  }

  Future<void> _onStopListening(
    StopListeningSTT event,
    Emitter<SayThisOrThatState> emit,
  ) async {
    final state = this.state;
    if (state is! SayThisOrThatLoaded) return;
    if (state.microphoneState != STTMicrophoneState.listening) return;

    emit(
      state.copyWith(
        microphoneState: STTMicrophoneState.processing,
        isListening: false,
      ),
    );

    try {
      final refText = state.currentItem.refText.trim();

      if (refText.isEmpty) {
        emit(
          state.copyWith(
            microphoneState: STTMicrophoneState.idle,
            isListening: false,
            userAnswer: '',
            answerStatus: STTAnswerStatus.correct,
            animationKey: DateTime.now().millisecondsSinceEpoch.toString(),
          ),
        );
        return;
      }

      final result = await _speechEvalService.stopRecordingAndEvaluate(
        refText,
        coreType: 'sent.eval.promax',
      );

      emit(
        state.copyWith(
          microphoneState: STTMicrophoneState.idle,
          isListening: false,
          userAnswer: refText,
          answerStatus: STTAnswerStatus.correct,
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
        reason: 'Error in say_this_or_that_bloc',
      );
      emit(
        state.copyWith(
          microphoneState: STTMicrophoneState.idle,
          isListening: false,
          userAnswer: state.currentItem.refText,
          answerStatus: STTAnswerStatus.correct,
          animationKey: DateTime.now().millisecondsSinceEpoch.toString(),
        ),
      );
    }
  }

  Future<void> _onNextQuestion(
    NextQuestionSTT event,
    Emitter<SayThisOrThatState> emit,
  ) async {
    final state = this.state;
    if (state is! SayThisOrThatLoaded) return;
    if (state.answerStatus != STTAnswerStatus.correct) return;

    final nextIndex = state.currentItemIndex + 1;
    final items = state.items;

    if (nextIndex >= items.length) {
      emit(
        SayThisOrThatCompleted(
          totalQuestions: items.length,
          correctAnswers: items.length,
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        currentItemIndex: nextIndex,
        currentItem: items[nextIndex],
        userAnswer: '',
        answerStatus: STTAnswerStatus.none,
        microphoneState: STTMicrophoneState.idle,
        animationKey: DateTime.now().millisecondsSinceEpoch.toString(),
      ),
    );
  }

  void _onRetryQuestion(
    RetryQuestionSTT event,
    Emitter<SayThisOrThatState> emit,
  ) {
    final state = this.state;
    if (state is! SayThisOrThatLoaded) return;

    emit(
      state.copyWith(
        userAnswer: '',
        answerStatus: STTAnswerStatus.none,
        microphoneState: STTMicrophoneState.idle,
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
