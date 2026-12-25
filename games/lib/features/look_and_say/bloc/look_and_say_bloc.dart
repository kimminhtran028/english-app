import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mingo_games/features/look_and_say/repository/look_and_say_repository.dart';
import 'package:mingo_games/features/look_and_say/model/look_and_say_model.dart';
import 'package:mingo_games/utils/speech_service.dart';
import 'package:mingo_games/utils/speech_evaluation_service.dart';
import 'package:mingo_games/features/look_and_say/services/image_preload_service.dart';
import 'package:mingo_games/features/look_and_say/bloc/look_and_say_event.dart';
import 'package:mingo_games/features/look_and_say/bloc/look_and_say_state.dart';
import 'package:mingo_games/core/logging/logger_service.dart';

class LookAndSayBloc extends Bloc<LookAndSayEvent, LookAndSayState> {
  LookAndSayBloc({
    Map<String, dynamic>? gameData,
    this.useSpeechEvaluation = false,
  }) : _repository = LookAndSayRepository(),
       _speechService = SpeechService(),
       _speechEvalService =
           useSpeechEvaluation ? SpeechEvaluationService() : null,
       super(LookAndSayLoading()) {
    on<LoadLookAndSay>(_onLoad);
    on<StartListening>(_onStartListening);
    on<StopListening>(_onStopListening);
    on<UpdateAnswer>(_onUpdateAnswer);
    on<CheckAnswer>(_onCheckAnswer);
    on<NextQuestion>(_onNextQuestion);
    on<RetryQuestion>(_onRetryQuestion);

    if (!useSpeechEvaluation) {
      _speechService.onResult = (result) {
        add(UpdateAnswer(result));
      };
    }
  }

  final bool useSpeechEvaluation;
  final LookAndSayRepository _repository;
  final SpeechService _speechService;
  final SpeechEvaluationService? _speechEvalService;

  Stream<double> get dbLevelStream => _speechEvalService?.dbLevelStream ?? const Stream.empty();

  int? _listeningForItemIndex;

  Future<void> _onLoad(
    LoadLookAndSay event,
    Emitter<LookAndSayState> emit,
  ) async {
    try {
      List<LookAndSayItem> items;

      if (event.gameData != null) {
        final content = event.gameData!['content'] as Map<String, dynamic>?;
        if (content != null) {
          final subItems = content['items'] as List<dynamic>?;
          if (subItems != null) {
            items =
                subItems
                    .map((subItem) {
                      if (subItem is Map<String, dynamic>) {
                        final text =
                            subItem['text']?.toString() ??
                            subItem['sentence']?.toString() ??
                            '';
                        final newContent = {
                          'sentence': text,
                          'sample': subItem['image'] ?? subItem['sample'],
                          'audio': subItem['audio'],
                          'answers': [text],
                          'keywords': [text],
                          'question': 'What is this?',
                        };
                        return LookAndSayItem.fromJson({
                          'gameItemId': event.gameData!['gameItemId'] ?? 0,
                          'gameId': event.gameData!['gameId'] ?? 0,
                          'gameLessonId': event.gameData!['gameLessonId'],
                          'name': event.gameData!['name'],
                          'content': newContent,
                        });
                      }
                      return LookAndSayItem.fromJson(
                        {},
                      ); // Fallback for bad data
                    })
                    .where((item) => item.sentence.isNotEmpty)
                    .toList();
          } else {
            // Fallback for single item structure
            items = [
              LookAndSayItem.fromJson({
                'gameItemId': event.gameData!['gameItemId'] ?? 0,
                'gameId': event.gameData!['gameId'] ?? 0,
                'gameLessonId': event.gameData!['gameLessonId'],
                'name': event.gameData!['name'],
                'content': content,
              }),
            ];
          }
        } else {
          items = [];
        }
      } else {
        final preloadService = LookAndSayImagePreloadService();
        if (preloadService.hasPreloaded &&
            preloadService.cachedItems.isNotEmpty) {
          items = List<LookAndSayItem>.from(preloadService.cachedItems);
        } else {
          try {
            final response = await _repository.getLookAndSayItems();
            items = response.items;
          } catch (_) {
            items = [];
          }
        }
      }

      if (items.isEmpty) {
        emit(LookAndSayError('No games available'));
        return;
      }

      emit(
        LookAndSayLoaded(
          items: items,
          currentItemIndex: 0,
          currentItem: items[0],
          animationKey: DateTime.now().millisecondsSinceEpoch.toString(),
          isMixMode: event.gameData != null,
        ),
      );
    } catch (_) {
      emit(LookAndSayError('Failed to load games'));
    }
  }

  Future<void> _onStartListening(
    StartListening event,
    Emitter<LookAndSayState> emit,
  ) async {
    final state = this.state;
    if (state is! LookAndSayLoaded) return;
    if (state.microphoneState != MicrophoneState.idle ||
        state.answerStatus != AnswerStatus.none)
      return;

    try {
      _listeningForItemIndex = state.currentItemIndex;

      emit(
        state.copyWith(
          microphoneState: MicrophoneState.listening,
          isListening: true,
        ),
      );

      if (useSpeechEvaluation && _speechEvalService != null) {
        // Use speech evaluation service (record audio)
        await _speechEvalService.startRecording();
      } else {
        // Use traditional speech-to-text
        await _speechService.startListening();
      }
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in look_and_say_bloc',
      );
      _listeningForItemIndex = null;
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
    Emitter<LookAndSayState> emit,
  ) async {
    final state = this.state;
    if (state is! LookAndSayLoaded) return;
    if (state.microphoneState != MicrophoneState.listening) return;

    if (useSpeechEvaluation && _speechEvalService != null) {
      // Show processing state
      emit(
        state.copyWith(
          microphoneState: MicrophoneState.processing,
          isListening: false,
        ),
      );

      try {
        // Stop recording, convert to base64, and call API
        final refText = state.currentItem.sentence;
        final result = await _speechEvalService.stopRecordingAndEvaluate(
          refText,
          coreType: 'sent.eval.promax',
        );

        // debugPrint(
        //   '[LookAndSayBloc] Speech eval result: score=${result.score}, isCorrect=${result.isCorrect}',
        // );

        // Determine answer status based on API result
        // We now ignore the actual result and always mark as correct as per requirement "ko check đúng sai"
        const answerStatus = AnswerStatus.correct;

        emit(
          state.copyWith(
            microphoneState: MicrophoneState.idle,
            isListening: false,
            // Show the correct sentence as the user answer so it can be colored correctly
            userAnswer: state.currentItem.sentence,
            answerStatus: answerStatus,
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
          reason: 'Error in look_and_say_bloc',
        ); // debugPrint('[LookAndSayBloc] Speech eval error: $e');
        emit(
          state.copyWith(
            microphoneState: MicrophoneState.idle,
            isListening: false,
            userAnswer: '',
            answerStatus: AnswerStatus.incorrect,
            animationKey: DateTime.now().millisecondsSinceEpoch.toString(),
          ),
        );
      }
    } else {
      // Traditional speech-to-text flow
      await _speechService.stopListening();
      emit(
        state.copyWith(
          microphoneState: MicrophoneState.idle,
          isListening: false,
        ),
      );
      add(CheckAnswer());
    }
  }

  void _onUpdateAnswer(UpdateAnswer event, Emitter<LookAndSayState> emit) {
    final state = this.state;
    if (state is! LookAndSayLoaded) return;
    if (_listeningForItemIndex != null &&
        state.currentItemIndex != _listeningForItemIndex) {
      return;
    }

    final trimmed = event.answer.trim();
    emit(state.copyWith(userAnswer: trimmed));
    if (trimmed.isNotEmpty) {
      add(CheckAnswer());
    }
  }

  void _onCheckAnswer(CheckAnswer event, Emitter<LookAndSayState> emit) {
    final state = this.state;
    if (state is! LookAndSayLoaded) return;
    if (state.userAnswer.isEmpty) return;
    if (state.microphoneState != MicrophoneState.idle) return;

    // If using speech evaluation, answer is already determined in _onStopListening
    if (useSpeechEvaluation) return;

    final userAnswer = state.userAnswer.toLowerCase().trim();
    final correctAnswers =
        state.currentItem.answers
            .map((a) => a.toLowerCase().trim())
            .where((a) => a.isNotEmpty)
            .toList();
    final isCorrect = correctAnswers.any((a) => a == userAnswer);

    emit(
      state.copyWith(
        answerStatus: isCorrect ? AnswerStatus.correct : AnswerStatus.incorrect,
        animationKey: DateTime.now().millisecondsSinceEpoch.toString(),
      ),
    );
  }

  Future<void> _onNextQuestion(
    NextQuestion event,
    Emitter<LookAndSayState> emit,
  ) async {
    final state = this.state;
    if (state is! LookAndSayLoaded) return;
    if (state.answerStatus != AnswerStatus.correct) return;

    final nextIndex = state.currentItemIndex + 1;
    List<LookAndSayItem> items = state.items;

    if (nextIndex >= items.length) {
      final preloadService = LookAndSayImagePreloadService();
      if (preloadService.hasPreloaded) {
        await preloadService.loadMoreItems();
        if (preloadService.cachedItems.length > items.length) {
          items = List<LookAndSayItem>.from(preloadService.cachedItems);
        }
      }
      if (nextIndex >= items.length) {
        emit(
          LookAndSayCompleted(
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

  void _onRetryQuestion(RetryQuestion event, Emitter<LookAndSayState> emit) {
    final state = this.state;
    if (state is! LookAndSayLoaded) return;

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
    _speechService.dispose();
    _speechEvalService?.dispose();
    return super.close();
  }
}
