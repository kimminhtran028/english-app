import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:mingo_games/core/services/streak_service.dart';
import 'package:mingo_games/features/mix_mode/core/mix_mode_game_adapter.dart';
import '../mix/spot_the_difference_mix_adapter.dart';
import '../model/spot_the_difference_model.dart';
import '../services/audio_service.dart';
import '../services/tts_service.dart';
import '../repository/spot_the_difference_repository.dart';
import '../services/image_preload_service.dart';
import 'spot_the_difference_event.dart';
import 'spot_the_difference_state.dart';
import 'package:mingo_games/core/logging/logger_service.dart';

class SpotTheDifferenceBloc
    extends Bloc<SpotTheDifferenceEvent, SpotTheDifferenceState> {
  SpotTheDifferenceBloc({
    Map<String, dynamic>? gameData,
    MixModeGameAdapter<WordQuestion>? mixAdapter,
  }) : _mixAdapter =
           mixAdapter ?? SpotTheDifferenceMixAdapter(gameData: gameData),
       _audioService = AudioService(),
       _ttsService = TtsService(),
       _repository = SpotTheDifferenceRepository(),
       _streakService = StreakService(),
       super(SpotTheDifferenceInitial()) {
    on<LoadSpotTheDifference>(_onLoadSpotTheDifference);
    on<SelectAnswer>(_onSelectAnswer);
    on<NextQuestion>(_onNextQuestion);
    on<RetryQuestion>(_onRetryQuestion);
    on<RestartGame>(_onRestartGame);
    on<SpeakWord>(_onSpeakWord);
    on<StopAudio>(_onStopAudio);
    on<CongratsOverlayComplete>(_onCongratsOverlayComplete);
    on<LoadMoreQuestions>(_onLoadMore);
  }

  final MixModeGameAdapter<WordQuestion> _mixAdapter;
  final AudioService _audioService;
  final TtsService _ttsService;
  final SpotTheDifferenceRepository _repository;
  final StreakService _streakService;

  bool get _isMixMode => _mixAdapter.isMixMode;
  int _correctAnswers = 0;

  Future<void> _onLoadSpotTheDifference(
    LoadSpotTheDifference event,
    Emitter<SpotTheDifferenceState> emit,
  ) async {
    emit(SpotTheDifferenceLoading());

    try {
      await _audioService.initialize();
      await _ttsService.initialize();

      List<WordQuestion> questions;
      int totalLoaded = 0;

      if (_isMixMode) {
        questions = _mixAdapter.parseQuestions();
        totalLoaded = questions.length;
      } else {
        final preloadService = SpotTheDifferenceImagePreloadService();
        if (preloadService.hasPreloaded &&
            preloadService.cachedQuestions.isNotEmpty) {
          questions = List.from(preloadService.cachedQuestions);
        } else {
          questions = await _repository.fetchQuestions();
        }
        totalLoaded = questions.length;
      }

      if (questions.isEmpty) {
        throw Exception('No questions available');
      }
      final currentQuestion = questions.first;
      currentQuestion.answers.shuffle();

      final progress = GameProgress(
        currentQuestionIndex: 0,
        totalQuestions: questions.length,
      );
      if (!_isMixMode) {
        _streakService.startSession(totalTargets: progress.totalQuestions);
      }

      emit(
        SpotTheDifferenceLoaded(
          questions: questions,
          currentQuestionIndex: 0,
          currentQuestion: currentQuestion,
          answerStatus: AnswerStatus.playing,
          progress: progress,
          totalLoaded: totalLoaded,
        ),
      );
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in spot_the_difference_bloc',
      );
      emit(SpotTheDifferenceError('Failed to load game: $e'));
    }
  }

  Future<void> _onSelectAnswer(
    SelectAnswer event,
    Emitter<SpotTheDifferenceState> emit,
  ) async {
    if (state is! SpotTheDifferenceLoaded) return;

    final currentState = state as SpotTheDifferenceLoaded;
    if (currentState.answerStatus != AnswerStatus.playing ||
        currentState.isProcessing) {
      return;
    }

    final selectedOption =
        currentState.currentQuestion.answers[event.answerIndex];

    await _audioService.stopAll();

    emit(
      currentState.copyWith(selectedOption: selectedOption, isProcessing: true),
    );

    final isCorrect = selectedOption.isCorrect;

    if (isCorrect) {
      _correctAnswers++;
      if (!_isMixMode) {
        _streakService.recordAnswer(isCorrect: true);
      }
      await _audioService.playCorrectSound();
    } else {
      if (!_isMixMode) {
        _streakService.recordAnswer(isCorrect: false);
      }
      await _audioService.playWrongSound();
    }

    if (state is! SpotTheDifferenceLoaded) return;
    final latestState = state as SpotTheDifferenceLoaded;

    emit(
      latestState.copyWith(
        answerStatus: isCorrect ? AnswerStatus.correct : AnswerStatus.wrong,
        isProcessing: false,
      ),
    );

    if (!isCorrect) {
      await Future.delayed(const Duration(milliseconds: 500));
      final optionAudio = selectedOption.audio;
      if (optionAudio != null && optionAudio.isNotEmpty) {
        await _audioService.playWordUrl(optionAudio);
        await Future.delayed(const Duration(milliseconds: 300));
      } else {
        await Future.delayed(const Duration(milliseconds: 700));
      }
      if (state is! SpotTheDifferenceLoaded) return;
      final retryState = state as SpotTheDifferenceLoaded;
      if (retryState.answerStatus != AnswerStatus.wrong) return;

      emit(
        retryState.copyWith(
          answerStatus: AnswerStatus.playing,
          setSelectedOptionNull: true,
          isProcessing: false,
        ),
      );
    }
  }

  void _onNextQuestion(
    NextQuestion event,
    Emitter<SpotTheDifferenceState> emit,
  ) {
    if (state is! SpotTheDifferenceLoaded) return;

    final currentState = state as SpotTheDifferenceLoaded;
    final nextIndex = currentState.currentQuestionIndex + 1;

    if (nextIndex >= currentState.questions.length) {
      emit(
        SpotTheDifferenceCompleted(
          totalQuestions: currentState.questions.length,
          correctAnswers: _correctAnswers,
        ),
      );
      return;
    }

    final nextQuestion = currentState.questions[nextIndex];
    nextQuestion.answers.shuffle();

    final progress = currentState.progress.copyWith(
      currentQuestionIndex: nextIndex,
    );

    final updatedState = currentState.copyWith(
      currentQuestionIndex: nextIndex,
      currentQuestion: nextQuestion,
      answerStatus: AnswerStatus.playing,
      setSelectedOptionNull: true,
      isProcessing: false,
      progress: progress,
    );
    emit(updatedState);

    final remainingItems = updatedState.questions.length - nextIndex - 1;
    if ((nextIndex % 20 == 16 || remainingItems <= 3) &&
        !updatedState.isLoadingMore) {
      add(LoadMoreQuestions());
    }
  }

  void _onRetryQuestion(
    RetryQuestion event,
    Emitter<SpotTheDifferenceState> emit,
  ) {
    if (state is! SpotTheDifferenceLoaded) return;

    final currentState = state as SpotTheDifferenceLoaded;

    emit(
      currentState.copyWith(
        answerStatus: AnswerStatus.playing,
        setSelectedOptionNull: true,
        isProcessing: false,
      ),
    );
  }

  Future<void> _onCongratsOverlayComplete(
    CongratsOverlayComplete event,
    Emitter<SpotTheDifferenceState> emit,
  ) async {
    if (state is! SpotTheDifferenceLoaded) return;

    final currentState = state as SpotTheDifferenceLoaded;
    if (currentState.answerStatus != AnswerStatus.correct ||
        currentState.selectedOption == null) {
      return;
    }

    await _advanceAfterCorrectAnswer(emit);
  }

  Future<void> _advanceAfterCorrectAnswer(
    Emitter<SpotTheDifferenceState> emit,
  ) async {
    if (state is! SpotTheDifferenceLoaded) return;
    final currentState = state as SpotTheDifferenceLoaded;
    if (currentState.answerStatus != AnswerStatus.correct) return;

    final nextIndex = currentState.currentQuestionIndex + 1;

    if (nextIndex >= currentState.questions.length) {
      if (_isMixMode) {
        emit(
          SpotTheDifferenceCompleted(
            correctAnswers: _correctAnswers,
            totalQuestions: currentState.questions.length,
          ),
        );
      } else if (!currentState.isLoadingMore) {
        add(LoadMoreQuestions());
      }
      return;
    }

    final nextQuestion = currentState.questions[nextIndex];
    nextQuestion.answers.shuffle();

    final progress = currentState.progress.copyWith(
      currentQuestionIndex: nextIndex,
    );

    final updatedState = currentState.copyWith(
      currentQuestionIndex: nextIndex,
      currentQuestion: nextQuestion,
      answerStatus: AnswerStatus.playing,
      setSelectedOptionNull: true,
      isProcessing: false,
      progress: progress,
    );
    emit(updatedState);

    final remainingItems = updatedState.questions.length - nextIndex - 1;
    if ((nextIndex % 20 == 16 || remainingItems <= 3) &&
        !updatedState.isLoadingMore) {
      add(LoadMoreQuestions());
    }
  }

  Future<void> _onLoadMore(
    LoadMoreQuestions event,
    Emitter<SpotTheDifferenceState> emit,
  ) async {
    if (state is! SpotTheDifferenceLoaded) return;
    final currentState = state as SpotTheDifferenceLoaded;
    if (currentState.isLoadingMore) return;

    if (_isMixMode) {
      return;
    }

    emit(currentState.copyWith(isLoadingMore: true));
    try {
      final newQuestions = await _repository.fetchQuestions(
        startRecord: currentState.totalLoaded,
        pageSize: 20,
      );

      if (newQuestions.isEmpty) {
        if (currentState.currentQuestionIndex >=
            currentState.questions.length - 1) {
          emit(
            SpotTheDifferenceCompleted(
              totalQuestions: currentState.questions.length,
              correctAnswers: _correctAnswers,
            ),
          );
        } else {
          emit(currentState.copyWith(isLoadingMore: false));
        }
        return;
      }

      newQuestions.shuffle();
      final updatedQuestions = List<WordQuestion>.from(currentState.questions)
        ..addAll(newQuestions);
      final newTotalLoaded = currentState.totalLoaded + newQuestions.length;
      _streakService.updateTotalTargets(updatedQuestions.length);

      if (currentState.currentQuestionIndex >=
          currentState.questions.length - 1) {
        final nextIndex = currentState.currentQuestionIndex + 1;
        if (nextIndex < updatedQuestions.length) {
          final nextQuestion = updatedQuestions[nextIndex];
          nextQuestion.answers.shuffle();
          emit(
            currentState.copyWith(
              questions: updatedQuestions,
              currentQuestionIndex: nextIndex,
              currentQuestion: nextQuestion,
              answerStatus: AnswerStatus.playing,
              setSelectedOptionNull: true,
              isProcessing: false,
              progress: currentState.progress.copyWith(
                currentQuestionIndex: nextIndex,
                totalQuestions: updatedQuestions.length,
              ),
              isLoadingMore: false,
              totalLoaded: newTotalLoaded,
            ),
          );
          return;
        }
      }

      emit(
        currentState.copyWith(
          questions: updatedQuestions,
          isLoadingMore: false,
          totalLoaded: newTotalLoaded,
          progress: currentState.progress.copyWith(
            totalQuestions: updatedQuestions.length,
          ),
        ),
      );
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in spot_the_difference_bloc',
      );
      emit(currentState.copyWith(isLoadingMore: false));
    }
  }

  void _onRestartGame(RestartGame event, Emitter<SpotTheDifferenceState> emit) {
    _correctAnswers = 0;
    _streakService.resetSession();
    add(LoadSpotTheDifference());
  }

  Future<void> _onSpeakWord(
    SpeakWord event,
    Emitter<SpotTheDifferenceState> emit,
  ) async {
    if (state is! SpotTheDifferenceLoaded) return;

    final currentState = state as SpotTheDifferenceLoaded;
    if (currentState.answerStatus != AnswerStatus.playing ||
        currentState.selectedOption != null) {
      return;
    }

    if (currentState.currentQuestion.audio != null &&
        currentState.currentQuestion.audio!.isNotEmpty) {
      await _audioService.playWordUrl(currentState.currentQuestion.audio);
    } else {
      await _ttsService.speak(currentState.currentQuestion.word);
    }
  }

  Future<void> _onStopAudio(
    StopAudio event,
    Emitter<SpotTheDifferenceState> emit,
  ) async {
    await _audioService.stopAll();
  }

  @override
  Future<void> close() {
    _audioService.dispose();
    _ttsService.dispose();
    _streakService.resetSession();
    return super.close();
  }
}
