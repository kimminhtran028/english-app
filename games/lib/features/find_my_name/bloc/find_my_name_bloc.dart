import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:mingo_games/core/services/streak_service.dart';
import 'package:mingo_games/features/mix_mode/core/mix_mode_game_adapter.dart';

import '../model/find_my_name_model.dart';
import '../services/audio_service.dart';
import '../services/tts_service.dart';
import '../repository/find_my_name_repository.dart';
import '../services/image_preload_service.dart';
import '../mix/find_my_name_mix_adapter.dart';
import 'find_my_name_event.dart';
import 'find_my_name_state.dart';
import 'package:mingo_games/core/logging/logger_service.dart';

class FindMyNameBloc extends Bloc<FindMyNameEvent, FindMyNameState> {
  FindMyNameBloc({MixModeGameAdapter<WordQuestion>? mixAdapter})
    : _mixAdapter = mixAdapter ?? FindMyNameMixAdapter(gameData: null),
      _audioService = AudioService(),
      _ttsService = TtsService(),
      _repository = FindMyNameRepository(),
      _streakService = StreakService(),
      super(FindMyNameInitial()) {
    on<LoadFindMyName>(_onLoadFindMyName);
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
  final FindMyNameRepository _repository;
  final StreakService _streakService;

  int _correctAnswers = 0;

  bool get _isMixMode => _mixAdapter.isMixMode;

  Future<void> _onLoadFindMyName(
    LoadFindMyName event,
    Emitter<FindMyNameState> emit,
  ) async {
    emit(FindMyNameLoading());

    try {
      await _audioService.initialize();
      await _ttsService.initialize();

      List<WordQuestion> questions;
      int totalLoaded = 0;

      if (_isMixMode) {
        questions = _mixAdapter.parseQuestions();
        totalLoaded = questions.length;
      } else {
        final preloadService = FindMyNameImagePreloadService();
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
        FindMyNameLoaded(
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
        reason: 'Error in find_my_name_bloc',
      );
      emit(FindMyNameError('Failed to load game: $e'));
    }
  }

  Future<void> _onSelectAnswer(
    SelectAnswer event,
    Emitter<FindMyNameState> emit,
  ) async {
    if (state is! FindMyNameLoaded) return;

    final currentState = state as FindMyNameLoaded;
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
    } else {
      if (!_isMixMode) {
        _streakService.recordAnswer(isCorrect: false);
      }
      await _audioService.playWrongSound();
    }

    if (state is! FindMyNameLoaded) return;
    final latestState = state as FindMyNameLoaded;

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
      if (state is! FindMyNameLoaded) return;
      final retryState = state as FindMyNameLoaded;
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

  void _onNextQuestion(NextQuestion event, Emitter<FindMyNameState> emit) {
    if (state is! FindMyNameLoaded) return;

    final currentState = state as FindMyNameLoaded;
    final nextIndex = currentState.currentQuestionIndex + 1;

    if (nextIndex >= currentState.questions.length) {
      if (_isMixMode) {
        emit(
          FindMyNameCompleted(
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

  Future<void> _onCongratsOverlayComplete(
    CongratsOverlayComplete event,
    Emitter<FindMyNameState> emit,
  ) async {
    if (state is! FindMyNameLoaded) return;

    final currentState = state as FindMyNameLoaded;
    if (currentState.answerStatus != AnswerStatus.correct ||
        currentState.selectedOption == null) {
      return;
    }

    await _advanceAfterCorrectAnswer(emit);
  }

  Future<void> _advanceAfterCorrectAnswer(Emitter<FindMyNameState> emit) async {
    if (state is! FindMyNameLoaded) return;
    final currentState = state as FindMyNameLoaded;
    if (currentState.answerStatus != AnswerStatus.correct) return;

    final nextIndex = currentState.currentQuestionIndex + 1;

    if (nextIndex >= currentState.questions.length) {
      if (_isMixMode) {
        emit(
          FindMyNameCompleted(
            totalQuestions: currentState.questions.length,
            correctAnswers: _correctAnswers,
          ),
        );
      } else {
        if (!currentState.isLoadingMore) {
          add(LoadMoreQuestions());
        }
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

  void _onRetryQuestion(RetryQuestion event, Emitter<FindMyNameState> emit) {
    if (state is! FindMyNameLoaded) return;

    final currentState = state as FindMyNameLoaded;

    emit(
      currentState.copyWith(
        answerStatus: AnswerStatus.playing,
        setSelectedOptionNull: true,
        isProcessing: false,
      ),
    );
  }

  Future<void> _onLoadMore(
    LoadMoreQuestions event,
    Emitter<FindMyNameState> emit,
  ) async {
    if (state is! FindMyNameLoaded) return;
    final currentState = state as FindMyNameLoaded;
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
            FindMyNameCompleted(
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
        reason: 'Error in find_my_name_bloc',
      );
      emit(currentState.copyWith(isLoadingMore: false));
    }
  }

  void _onRestartGame(RestartGame event, Emitter<FindMyNameState> emit) {
    _correctAnswers = 0;
    _streakService.resetSession();
    add(LoadFindMyName());
  }

  Future<void> _onSpeakWord(
    SpeakWord event,
    Emitter<FindMyNameState> emit,
  ) async {
    if (state is! FindMyNameLoaded) return;

    final currentState = state as FindMyNameLoaded;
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
    Emitter<FindMyNameState> emit,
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
