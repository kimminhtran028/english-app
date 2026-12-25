import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:mingo_games/core/services/streak_service.dart';
import 'package:mingo_games/features/mix_mode/core/mix_mode_game_adapter.dart';

import '../model/lets_count_model.dart';
import '../services/index.dart';
import '../repository/lets_count_repository.dart';
import '../mix/lets_count_mix_adapter.dart';
import 'lets_count_event.dart';
import 'lets_count_state.dart';
import 'package:mingo_games/core/logging/logger_service.dart';

class LetsCountBloc extends Bloc<LetsCountEvent, LetsCountState> {
  static const int _pageSize = 20;

  LetsCountBloc({MixModeGameAdapter<CountQuestion>? mixAdapter})
    : _mixAdapter = mixAdapter ?? LetsCountMixAdapter(gameData: null),
      _audioService = AudioService(),
      _repository = LetsCountRepository(),
      _streakService = StreakService(),
      super(LetsCountInitial()) {
    on<LoadLetsCount>(_onLoadLetsCount);
    on<SelectAnswer>(_onSelectAnswer);
    on<CheckAnswer>(_onCheckAnswer);
    on<NextQuestion>(_onNextQuestion);
    on<CongratsOverlayComplete>(_onCongratsOverlayComplete);
    on<StopAudio>(_onStopAudio);
    on<RetryQuestion>(_onRetryQuestion);
    on<RestartGame>(_onRestartGame);
    on<LoadMoreQuestions>(_onLoadMoreQuestions);
  }

  final MixModeGameAdapter<CountQuestion> _mixAdapter;
  final AudioService _audioService;
  final LetsCountRepository _repository;
  final StreakService _streakService;

  int _correctAnswers = 0;

  bool get _isMixMode => _mixAdapter.isMixMode;

  Future<void> _onLoadLetsCount(
    LoadLetsCount event,
    Emitter<LetsCountState> emit,
  ) async {
    emit(LetsCountLoading());

    try {
      await _audioService.initialize();

      List<CountQuestion> questions;
      int totalLoaded = 0;

      if (_isMixMode) {
        questions = _mixAdapter.parseQuestions();
        totalLoaded = questions.length;
      } else {
        final preloadService = LetsCountImagePreloadService();
        if (preloadService.hasPreloaded &&
            preloadService.cachedQuestions.isNotEmpty) {
          questions = List<CountQuestion>.from(preloadService.cachedQuestions);
          totalLoaded = questions.length;
        } else {
          questions = await _repository.fetchQuestions(
            startRecord: 0,
            pageSize: _pageSize,
          );
          totalLoaded = questions.length;
        }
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
        LetsCountLoaded(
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
        reason: 'Error in lets_count_bloc',
      );
      emit(LetsCountError('Failed to load game: $e'));
    }
  }

  Future<void> _onSelectAnswer(
    SelectAnswer event,
    Emitter<LetsCountState> emit,
  ) async {
    if (state is! LetsCountLoaded) return;

    final currentState = state as LetsCountLoaded;
    if (currentState.answerStatus != AnswerStatus.playing) return;

    final selectedOption =
        currentState.currentQuestion.answers[event.answerIndex];

    final isCorrect = selectedOption.isCorrect;

    final updatedState = currentState.copyWith(
      selectedOption: selectedOption,
      isProcessing: true,
      answerStatus: isCorrect ? AnswerStatus.correct : AnswerStatus.wrong,
    );
    emit(updatedState);

    if (isCorrect) {
      _correctAnswers++;
      _streakService.recordAnswer(isCorrect: true);
    } else {
      if (!_isMixMode) {
        _streakService.recordAnswer(isCorrect: false);
      }

      final optionAudio = selectedOption.audioUrl;
      if (optionAudio != null && optionAudio.isNotEmpty) {
        await _audioService.playQuestionAudio(optionAudio);
      }

      await Future.delayed(const Duration(milliseconds: 200));

      if (state is LetsCountLoaded) {
        final retryState = state as LetsCountLoaded;
        if (retryState.answerStatus == AnswerStatus.wrong) {
          emit(
            retryState.copyWith(
              answerStatus: AnswerStatus.playing,
              setSelectedOptionNull: true,
              isProcessing: false,
            ),
          );
        }
      }
    }
  }

  Future<void> _onCheckAnswer(
    CheckAnswer event,
    Emitter<LetsCountState> emit,
  ) async {
    if (state is! LetsCountLoaded) return;

    final currentState = state as LetsCountLoaded;
    if (currentState.isProcessing || currentState.selectedOption == null) {
      return;
    }

    final isCorrect = currentState.selectedOption!.isCorrect;
    emit(
      currentState.copyWith(
        isProcessing: true,
        answerStatus: isCorrect ? AnswerStatus.correct : AnswerStatus.wrong,
      ),
    );

    if (isCorrect) {
      _correctAnswers++;
      if (!_isMixMode) {
        _streakService.recordAnswer(isCorrect: true);
      }
      await _audioService.playCorrectSound();
      emit(currentState.copyWith(isProcessing: false));
    } else {
      _streakService.recordAnswer(isCorrect: false);
      await _audioService.playWrongSound();
      emit(currentState.copyWith(isProcessing: false));
    }
  }

  void _onCongratsOverlayComplete(
    CongratsOverlayComplete event,
    Emitter<LetsCountState> emit,
  ) {
    if (state is! LetsCountLoaded) return;
    final currentState = state as LetsCountLoaded;
    if (currentState.answerStatus != AnswerStatus.correct) return;
    _advanceAfterCorrectAnswer(currentState, emit);
  }

  void _onNextQuestion(NextQuestion event, Emitter<LetsCountState> emit) {
    if (state is! LetsCountLoaded) return;

    final currentState = state as LetsCountLoaded;
    _advanceAfterCorrectAnswer(currentState, emit);
  }

  void _advanceAfterCorrectAnswer(
    LetsCountLoaded currentState,
    Emitter<LetsCountState> emit,
  ) {
    final nextIndex = currentState.currentQuestionIndex + 1;

    if (nextIndex >= currentState.questions.length) {
      if (_isMixMode) {
        emit(
          LetsCountCompleted(
            totalQuestions: currentState.questions.length,
            correctAnswers: _correctAnswers,
          ),
        );
      } else {
        if (!currentState.isLoadingMore) {
          add(LoadMoreQuestions());
          return;
        }
      }
      return;
    }

    final nextQuestion = currentState.questions[nextIndex];
    nextQuestion.answers.shuffle();

    final progress = currentState.progress.copyWith(
      currentQuestionIndex: nextIndex,
    );

    emit(
      currentState.copyWith(
        currentQuestionIndex: nextIndex,
        currentQuestion: nextQuestion,
        answerStatus: AnswerStatus.playing,
        setSelectedOptionNull: true,
        isProcessing: false,
        progress: progress,
      ),
    );
    _maybeTriggerLoadMore();
  }

  Future<void> _onStopAudio(
    StopAudio event,
    Emitter<LetsCountState> emit,
  ) async {
    await _audioService.stopAll();
  }

  void _onRetryQuestion(RetryQuestion event, Emitter<LetsCountState> emit) {
    if (state is! LetsCountLoaded) return;

    final currentState = state as LetsCountLoaded;
    final currentQuestion = currentState.currentQuestion;
    currentQuestion.answers.shuffle();

    emit(
      currentState.copyWith(
        currentQuestion: currentQuestion,
        answerStatus: AnswerStatus.playing,
        setSelectedOptionNull: true,
        isProcessing: false,
      ),
    );
  }

  void _onRestartGame(RestartGame event, Emitter<LetsCountState> emit) {
    _correctAnswers = 0;
    _streakService.resetSession();
    add(LoadLetsCount());
  }

  Future<void> _onLoadMoreQuestions(
    LoadMoreQuestions event,
    Emitter<LetsCountState> emit,
  ) async {
    if (state is! LetsCountLoaded) return;

    final currentState = state as LetsCountLoaded;
    if (currentState.isLoadingMore) return;

    if (_isMixMode) {
      return;
    }

    emit(currentState.copyWith(isLoadingMore: true));

    try {
      final newQuestions = await _repository.fetchQuestions(
        startRecord: currentState.totalLoaded,
        pageSize: _pageSize,
      );

      if (newQuestions.isEmpty) {
        if (currentState.currentQuestionIndex >=
                currentState.questions.length - 1 &&
            currentState.answerStatus == AnswerStatus.correct) {
          emit(
            LetsCountCompleted(
              totalQuestions: currentState.questions.length,
              correctAnswers: _correctAnswers,
            ),
          );
        } else {
          emit(currentState.copyWith(isLoadingMore: false));
        }
        return;
      }

      final updatedQuestions = List<CountQuestion>.from(currentState.questions)
        ..addAll(newQuestions);
      final newTotalLoaded = currentState.totalLoaded + newQuestions.length;
      _streakService.updateTotalTargets(updatedQuestions.length);

      final isAtLastQuestion =
          currentState.currentQuestionIndex >=
          currentState.questions.length - 1;

      if (isAtLastQuestion) {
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

      final preloadService = LetsCountImagePreloadService();
      if (preloadService.hasPreloaded) {
        preloadService.loadMoreQuestions();
      }
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in lets_count_bloc',
      );
      emit(currentState.copyWith(isLoadingMore: false));
    }
  }

  void _maybeTriggerLoadMore() {
    if (state is! LetsCountLoaded) return;
    if (_isMixMode) return;

    final currentState = state as LetsCountLoaded;
    final remainingQuestions =
        currentState.questions.length - currentState.currentQuestionIndex - 1;
    final isNearEnd = remainingQuestions <= 3;
    final alignsWithPageBoundary =
        currentState.currentQuestionIndex % _pageSize == _pageSize - 4;

    if ((isNearEnd || alignsWithPageBoundary) && !currentState.isLoadingMore) {
      add(LoadMoreQuestions());
    }
  }

  @override
  Future<void> close() {
    _audioService.dispose();
    _streakService.resetSession();
    return super.close();
  }
}
