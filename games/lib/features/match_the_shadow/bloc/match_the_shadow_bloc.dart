import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:mingo_games/core/services/streak_service.dart';
import 'package:mingo_games/features/mix_mode/core/mix_mode_game_adapter.dart';
import '../mix/match_the_shadow_mix_adapter.dart';
import '../model/match_the_shadow_model.dart';
import 'match_the_shadow_event.dart';
import 'match_the_shadow_state.dart';
import '../repository/match_the_shadow_repository.dart';
import '../services/image_preload_service.dart';
import 'package:mingo_games/features/match_the_picture/services/audio_service.dart';
import 'package:mingo_games/features/match_the_picture/services/tts_service.dart';
import 'package:mingo_games/core/logging/logger_service.dart';

class MatchTheShadowBloc
    extends Bloc<MatchTheShadowEvent, MatchTheShadowState> {
  MatchTheShadowBloc({MixModeGameAdapter<WordQuestion>? mixAdapter})
    : _mixAdapter = mixAdapter ?? MatchTheShadowMixAdapter(gameData: null),
      _repository = MatchTheShadowRepository(),
      _audioService = AudioService(),
      _ttsService = TtsService(),
      _streakService = StreakService(),
      super(MatchTheShadowInitial()) {
    on<LoadMatchTheShadow>(_onLoad);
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
  final MatchTheShadowRepository _repository;
  final AudioService _audioService;
  final TtsService _ttsService;
  final StreakService _streakService;

  int _correctAnswers = 0;

  bool get _isMixMode => _mixAdapter.isMixMode;

  Future<void> _onLoad(
    LoadMatchTheShadow event,
    Emitter<MatchTheShadowState> emit,
  ) async {
    emit(MatchTheShadowLoading());
    try {
      await _audioService.initialize();
      await _ttsService.initialize();

      List<WordQuestion> questions;
      int totalLoaded = 0;

      if (_isMixMode) {
        questions = _mixAdapter.parseQuestions();
        totalLoaded = questions.length;
      } else {
        final preloadService = MatchTheShadowImagePreloadService();
        if (preloadService.hasPreloaded &&
            preloadService.cachedQuestions.isNotEmpty) {
          questions = List.from(preloadService.cachedQuestions);
        } else {
          questions = await _repository.fetchQuestions(
            startRecord: 0,
            pageSize: 20,
          );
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
        MatchTheShadowLoaded(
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
        reason: 'Error in match_the_shadow_bloc',
      );
      emit(MatchTheShadowError('Failed to load game: $e'));
    }
  }

  Future<void> _onSelectAnswer(
    SelectAnswer event,
    Emitter<MatchTheShadowState> emit,
  ) async {
    if (state is! MatchTheShadowLoaded) return;
    final currentState = state as MatchTheShadowLoaded;
    if (currentState.answerStatus != AnswerStatus.playing ||
        currentState.isProcessing) {
      return;
    }

    final selected = currentState.currentQuestion.answers[event.answerIndex];
    await _audioService.stopAll();
    emit(currentState.copyWith(selectedOption: selected, isProcessing: true));

    final isCorrect = selected.isCorrect;

    if (isCorrect) {
      _correctAnswers++;
      if (!_isMixMode) {
        _streakService.recordAnswer(isCorrect: true);
      }
    } else {
      if (!_isMixMode) {
        _streakService.recordAnswer(isCorrect: false);
      }
    }

    if (state is! MatchTheShadowLoaded) return;
    final latestState = state as MatchTheShadowLoaded;

    // Emit border state immediately, then play audio concurrently
    emit(
      latestState.copyWith(
        answerStatus: isCorrect ? AnswerStatus.correct : AnswerStatus.wrong,
        isProcessing: false,
      ),
    );

    if (isCorrect) {
      // Show congrats animation immediately
      if (state is MatchTheShadowLoaded) {
        emit((state as MatchTheShadowLoaded).copyWith(showCongrats: true));
      }
    } else {
      await _audioService.playWrongSound();
    }

    if (!isCorrect) {
      await Future.delayed(const Duration(milliseconds: 200));
      final optionAudio = selected.audio;
      if (optionAudio != null && optionAudio.isNotEmpty) {
        await _audioService.playWordUrl(optionAudio);
        await Future.delayed(const Duration(milliseconds: 300));
      } else {
        await Future.delayed(const Duration(milliseconds: 700));
      }
      if (state is! MatchTheShadowLoaded) return;
      final retryState = state as MatchTheShadowLoaded;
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

  void _onNextQuestion(NextQuestion event, Emitter<MatchTheShadowState> emit) {
    if (state is! MatchTheShadowLoaded) return;
    final currentState = state as MatchTheShadowLoaded;

    if (currentState.currentQuestionIndex < currentState.questions.length - 1) {
      final nextIndex = currentState.currentQuestionIndex + 1;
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

      final remainingItems = currentState.questions.length - nextIndex - 1;
      if ((nextIndex % 20 == 16 || remainingItems <= 3) &&
          !currentState.isLoadingMore) {
        add(LoadMoreQuestions());
      }
    } else {
      if (_isMixMode) {
        emit(
          MatchTheShadowCompleted(
            totalQuestions: currentState.questions.length,
            correctAnswers: _correctAnswers,
          ),
        );
      } else {
        if (!currentState.isLoadingMore) {
          add(LoadMoreQuestions());
          return;
        }

        final finalState = state;
        if (finalState is MatchTheShadowLoaded) {
          if (finalState.isLoadingMore) {
            return;
          }
          if (finalState.currentQuestionIndex <
              finalState.questions.length - 1) {
            return;
          }
        }

        emit(
          MatchTheShadowCompleted(
            totalQuestions: currentState.questions.length,
            correctAnswers: _correctAnswers,
          ),
        );
      }
    }
  }

  void _onRetryQuestion(
    RetryQuestion event,
    Emitter<MatchTheShadowState> emit,
  ) {
    if (state is! MatchTheShadowLoaded) return;
    final s = state as MatchTheShadowLoaded;
    emit(
      s.copyWith(
        answerStatus: AnswerStatus.playing,
        setSelectedOptionNull: true,
        isProcessing: false,
      ),
    );
  }

  Future<void> _onCongratsOverlayComplete(
    CongratsOverlayComplete event,
    Emitter<MatchTheShadowState> emit,
  ) async {
    if (state is! MatchTheShadowLoaded) return;

    final currentState = state as MatchTheShadowLoaded;
    if (currentState.answerStatus != AnswerStatus.correct ||
        currentState.selectedOption == null) {
      return;
    }

    await _advanceAfterCorrectAnswer(emit);
  }

  Future<void> _advanceAfterCorrectAnswer(
    Emitter<MatchTheShadowState> emit,
  ) async {
    if (state is! MatchTheShadowLoaded) return;
    final currentState = state as MatchTheShadowLoaded;
    if (currentState.answerStatus != AnswerStatus.correct) return;

    final nextIndex = currentState.currentQuestionIndex + 1;
    if (nextIndex >= currentState.questions.length) {
      if (_isMixMode) {
        emit(
          MatchTheShadowCompleted(
            totalQuestions: currentState.questions.length,
            correctAnswers: _correctAnswers,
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

  void _onRestartGame(RestartGame event, Emitter<MatchTheShadowState> emit) {
    _correctAnswers = 0;
    add(LoadMatchTheShadow());
  }

  Future<void> _onSpeakWord(
    SpeakWord event,
    Emitter<MatchTheShadowState> emit,
  ) async {
    if (state is! MatchTheShadowLoaded) return;
    final s = state as MatchTheShadowLoaded;
    if (s.answerStatus != AnswerStatus.playing || s.selectedOption != null) {
      return;
    }

    try {
      if (s.currentQuestion.audio != null &&
          s.currentQuestion.audio!.isNotEmpty) {
        await _audioService.playWordUrl(s.currentQuestion.audio);
      } else {
        await _ttsService.speak(s.currentQuestion.word);
      }
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error speaking word in match_the_shadow_bloc',
      );
    }
  }

  Future<void> _onStopAudio(
    StopAudio event,
    Emitter<MatchTheShadowState> emit,
  ) async {
    await _audioService.stopAll();
  }

  Future<void> _onLoadMore(
    LoadMoreQuestions event,
    Emitter<MatchTheShadowState> emit,
  ) async {
    if (_isMixMode) return;
    if (state is! MatchTheShadowLoaded) return;
    final currentState = state as MatchTheShadowLoaded;
    if (currentState.isLoadingMore) return;

    emit(currentState.copyWith(isLoadingMore: true));
    try {
      final newQuestions = await _repository.fetchQuestions(
        startRecord: currentState.totalLoaded,
        pageSize: 20,
      );

      if (newQuestions.isEmpty || newQuestions.length < 20) {
        if (newQuestions.isNotEmpty) {
          newQuestions.shuffle();
          final updatedQuestions = List<WordQuestion>.from(
            currentState.questions,
          )..addAll(newQuestions);
          final newTotalLoaded = currentState.totalLoaded + newQuestions.length;
          _streakService.updateTotalTargets(updatedQuestions.length);

          final currentIndex = currentState.currentQuestionIndex;
          final oldQuestionsLength = currentState.questions.length;
          final isAtLastQuestion = currentIndex >= oldQuestionsLength - 1;

          if (isAtLastQuestion && updatedQuestions.length > currentIndex) {
            final nextIndex = currentIndex + 1;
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
        } else {
          if (currentState.currentQuestionIndex >=
              currentState.questions.length - 1) {
            emit(
              MatchTheShadowCompleted(
                totalQuestions: currentState.questions.length,
                correctAnswers: _correctAnswers,
              ),
            );
          } else {
            emit(currentState.copyWith(isLoadingMore: false));
          }
        }
        return;
      }

      newQuestions.shuffle();
      final updatedQuestions = List<WordQuestion>.from(currentState.questions)
        ..addAll(newQuestions);
      final newTotalLoaded = currentState.totalLoaded + newQuestions.length;
      _streakService.updateTotalTargets(updatedQuestions.length);

      final preloadService = MatchTheShadowImagePreloadService();
      if (preloadService.hasPreloaded) {
        preloadService.loadMoreQuestions();
      }

      final currentIndex = currentState.currentQuestionIndex;
      final oldQuestionsLength = currentState.questions.length;
      final isAtLastQuestion = currentIndex >= oldQuestionsLength - 1;

      if (isAtLastQuestion) {
        final nextIndex = currentIndex + 1;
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
        } else {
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
        }
      } else {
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
      }
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in match_the_shadow_bloc',
      );
      emit(currentState.copyWith(isLoadingMore: false));
    }
  }

  @override
  Future<void> close() {
    try {
      _audioService.dispose();
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in match_the_shadow_bloc',
      ); // Ignore errors during dispose
    }
    try {
      _ttsService.dispose();
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in match_the_shadow_bloc',
      ); // Ignore errors during dispose
    }
    _streakService.resetSession();
    return super.close();
  }
}
