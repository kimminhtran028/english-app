import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mingo_games/features/answer_the_question/repository/answer_the_question_repository.dart';
import 'package:mingo_games/features/answer_the_question/model/answer_the_question_model.dart';
import 'package:mingo_games/utils/speech_evaluation_service.dart';
import 'package:mingo_games/features/answer_the_question/bloc/answer_the_question_event.dart';
import 'package:mingo_games/features/answer_the_question/bloc/answer_the_question_state.dart';
import 'package:mingo_games/core/logging/logger_service.dart';

class AnswerTheQuestionBloc
    extends Bloc<AnswerTheQuestionEvent, AnswerTheQuestionState> {
  AnswerTheQuestionBloc({Map<String, dynamic>? gameData})
    : _repository = AnswerTheQuestionRepository(),
      _speechEvalService = SpeechEvaluationService(),
      _questionPlayer = AudioPlayer()..setReleaseMode(ReleaseMode.stop),
      super(AnswerTheQuestionLoading()) {
    on<LoadAnswerTheQuestion>(_onLoad);
    on<PlayQuestionAudioATQ>(_onPlayQuestionAudio);
    on<StopQuestionAudioATQ>(_onStopQuestionAudio);
    on<StartListeningATQ>(_onStartListening);
    on<StopListeningATQ>(_onStopListening);
    on<NextQuestionATQ>(_onNextQuestion);
    on<RetryQuestionATQ>(_onRetryQuestion);
  }

  Stream<double> get dbLevelStream => _speechEvalService.dbLevelStream;

  final AnswerTheQuestionRepository _repository;
  final SpeechEvaluationService _speechEvalService;
  // Dedicated player isolated from SoundService._player. Required because
  // CongratsOverlay.dispose() (inside SpeechScoreScreen) calls
  // SoundService.stop() unconditionally — if we shared the main player,
  // it would cut question audio between rounds and break onPlayerComplete
  // (stop()→play() is a known audioplayers 6.x hang).
  final AudioPlayer _questionPlayer;

  Future<void> _onLoad(
    LoadAnswerTheQuestion event,
    Emitter<AnswerTheQuestionState> emit,
  ) async {
    try {
      List<AnswerTheQuestionItem> items;

      if (event.gameData != null) {
        items = AnswerTheQuestionItem.fromJsonList(event.gameData!);
      } else {
        try {
          final response = await _repository.getItems();
          items = response.items;
        } catch (_) {
          items = [];
        }
      }

      if (items.isEmpty) {
        emit(AnswerTheQuestionError('No games available'));
        return;
      }

      emit(
        AnswerTheQuestionLoaded(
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
        reason: 'Error in answer_the_question_bloc',
      );
      print('[ATQ] Error loading: $e');
      emit(AnswerTheQuestionError('Failed to load games'));
    }
  }

  Future<void> _onPlayQuestionAudio(
    PlayQuestionAudioATQ event,
    Emitter<AnswerTheQuestionState> emit,
  ) async {
    final current = state;
    if (current is! AnswerTheQuestionLoaded) return;

    final audioUrl = current.currentItem.audio;
    if (audioUrl == null || audioUrl.isEmpty) return;

    emit(current.copyWith(isPlayingAudio: true));
    try {
      final completeFuture = _questionPlayer.onPlayerComplete.first
          .timeout(const Duration(seconds: 15));
      await _questionPlayer.play(UrlSource(audioUrl));
      await completeFuture;
    } catch (_) {
      // Swallow timeout/playback errors — we still need to release the UI.
    }
    final after = state;
    if (after is AnswerTheQuestionLoaded) {
      emit(after.copyWith(isPlayingAudio: false));
    }
  }

  Future<void> _onStopQuestionAudio(
    StopQuestionAudioATQ event,
    Emitter<AnswerTheQuestionState> emit,
  ) async {
    try {
      await _questionPlayer.stop();
    } catch (_) {}
    final after = state;
    if (after is AnswerTheQuestionLoaded && after.isPlayingAudio) {
      emit(after.copyWith(isPlayingAudio: false));
    }
  }

  Future<void> _onStartListening(
    StartListeningATQ event,
    Emitter<AnswerTheQuestionState> emit,
  ) async {
    final state = this.state;
    if (state is! AnswerTheQuestionLoaded) return;
    if (state.microphoneState != ATQMicrophoneState.idle ||
        state.answerStatus != ATQAnswerStatus.none) {
      return;
    }

    try {
      emit(
        state.copyWith(
          microphoneState: ATQMicrophoneState.listening,
          isListening: true,
        ),
      );
      await _speechEvalService.startRecording();
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in answer_the_question_bloc',
      );
      emit(
        state.copyWith(
          microphoneState: ATQMicrophoneState.idle,
          isListening: false,
        ),
      );
    }
  }

  Future<void> _onStopListening(
    StopListeningATQ event,
    Emitter<AnswerTheQuestionState> emit,
  ) async {
    final state = this.state;
    if (state is! AnswerTheQuestionLoaded) return;
    if (state.microphoneState != ATQMicrophoneState.listening) return;

    emit(
      state.copyWith(
        microphoneState: ATQMicrophoneState.processing,
        isListening: false,
      ),
    );

    try {
      final refText = state.currentItem.answer.trim();

      // Validate that answer is not empty
      if (refText.isEmpty) {
        emit(
          state.copyWith(
            microphoneState: ATQMicrophoneState.idle,
            isListening: false,
            userAnswer: '',
            answerStatus: ATQAnswerStatus.correct,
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
          microphoneState: ATQMicrophoneState.idle,
          isListening: false,
          userAnswer: refText,
          answerStatus: ATQAnswerStatus.correct,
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
        reason: 'Error in answer_the_question_bloc',
      );
      emit(
        state.copyWith(
          microphoneState: ATQMicrophoneState.idle,
          isListening: false,
          userAnswer: state.currentItem.answer,
          answerStatus: ATQAnswerStatus.correct,
          animationKey: DateTime.now().millisecondsSinceEpoch.toString(),
        ),
      );
    }
  }

  Future<void> _onNextQuestion(
    NextQuestionATQ event,
    Emitter<AnswerTheQuestionState> emit,
  ) async {
    final state = this.state;
    if (state is! AnswerTheQuestionLoaded) return;
    if (state.answerStatus != ATQAnswerStatus.correct) return;

    final nextIndex = state.currentItemIndex + 1;
    final items = state.items;

    if (nextIndex >= items.length) {
      emit(
        AnswerTheQuestionCompleted(
          totalQuestions: items.length,
          correctAnswers: items.length,
        ),
      );
      return;
    }

    final nextItem = items[nextIndex];

    // Audio playback is triggered by the view layer (via PlayQuestionAudioATQ)
    // after SpeechScoreScreen has fully disposed. Playing it here races with
    // CongratsOverlay.dispose() → SoundService.stop(), which cuts the audio.
    emit(
      state.copyWith(
        currentItemIndex: nextIndex,
        currentItem: nextItem,
        userAnswer: '',
        answerStatus: ATQAnswerStatus.none,
        microphoneState: ATQMicrophoneState.idle,
        animationKey: DateTime.now().millisecondsSinceEpoch.toString(),
        isPlayingAudio: false,
      ),
    );
  }

  void _onRetryQuestion(
    RetryQuestionATQ event,
    Emitter<AnswerTheQuestionState> emit,
  ) {
    final state = this.state;
    if (state is! AnswerTheQuestionLoaded) return;

    emit(
      state.copyWith(
        userAnswer: '',
        answerStatus: ATQAnswerStatus.none,
        microphoneState: ATQMicrophoneState.idle,
        animationKey: DateTime.now().millisecondsSinceEpoch.toString(),
      ),
    );
  }

  @override
  Future<void> close() {
    _speechEvalService.dispose();
    _questionPlayer.dispose();
    return super.close();
  }
}
