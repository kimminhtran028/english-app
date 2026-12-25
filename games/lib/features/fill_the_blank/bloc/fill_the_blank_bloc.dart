import 'dart:math';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mingo_games/utils/sound_service.dart';
import 'package:mingo_games/utils/speech_evaluation_service.dart';
import 'package:mingo_games/core/logging/logger_service.dart';
import '../model/fill_the_blank_model.dart';
import '../repository/fill_the_blank_repository.dart';
import '../mix/fill_the_blank_mix_adapter.dart';
import 'fill_the_blank_event.dart';
import 'fill_the_blank_state.dart';

const _kAlphabet = 'abcdefghijklmnopqrstuvwxyz';
final _kRandom = Random();

/// Pick one lowercase letter not present in [answers], for use as the distractor
/// option alongside the correct answers.
String pickWrongLetter(List<String> answers) {
  final set = answers
      .map((a) => a.trim().toLowerCase())
      .where((a) => a.isNotEmpty)
      .toSet();
  final candidates =
      _kAlphabet.split('').where((c) => !set.contains(c)).toList();
  if (candidates.isEmpty) return set.contains('a') ? 'b' : 'a';
  return candidates[_kRandom.nextInt(candidates.length)];
}

class FillTheBlankBloc extends Bloc<FillTheBlankEvent, FillTheBlankState> {
  FillTheBlankBloc({
    FillTheBlankRepository? repository,
    Map<String, dynamic>? gameData,
    SpeechEvaluationService? speechEvalService,
  })  : _repository = repository ?? FillTheBlankRepository(),
        _mixAdapter = FillTheBlankMixAdapter(gameData: gameData),
        _speechEvalService = speechEvalService ?? SpeechEvaluationService(),
        super(FillTheBlankInitial()) {
    on<LoadFillTheBlank>(_onLoad);
    on<SubmitAnswer>(_onSubmitAnswer);
    on<NextQuestion>(_onNextQuestion);
    on<RetryQuestion>(_onRetryQuestion);
    on<RevealFillTheBlankMic>(_onRevealMic);
    on<EnableFillTheBlankMic>(_onEnableMic);
    on<StartFillTheBlankListening>(_onStartListening);
    on<StopFillTheBlankListening>(_onStopListening);
  }

  final FillTheBlankRepository _repository;
  final FillTheBlankMixAdapter _mixAdapter;
  final SpeechEvaluationService _speechEvalService;

  /// Mic volume feed for the wave shown above the mic button.
  Stream<double> get dbLevelStream => _speechEvalService.dbLevelStream;

  bool get _isMixMode => _mixAdapter.isMixMode;

  String get _newKey => DateTime.now().millisecondsSinceEpoch.toString();

  Future<void> _onLoad(
    LoadFillTheBlank event,
    Emitter<FillTheBlankState> emit,
  ) async {
    emit(FillTheBlankLoading());

    try {
      List<FillTheBlankItem> items;
      if (_isMixMode) {
        items = _mixAdapter.parseQuestions();
      } else {
        final response = await _repository.getFillTheBlankItems();
        items = response.items;
      }

      items = items.where((item) => item.isValid).toList();
      if (items.isEmpty) {
        emit(FillTheBlankError('No questions available'));
        return;
      }

      final first = items.first;
      emit(
        FillTheBlankLoaded(
          items: items,
          currentItemIndex: 0,
          currentItem: first,
          answerStatus: AnswerStatus.playing,
          choices: first.buildChoices(pickWrongLetter(first.answers)),
          correctAnswers: 0,
          inputRevision: 0,
          animationKey: _newKey,
        ),
      );
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in fill_the_blank_bloc',
      );
      emit(FillTheBlankError(e.toString()));
    }
  }

  Future<void> _onSubmitAnswer(
    SubmitAnswer event,
    Emitter<FillTheBlankState> emit,
  ) async {
    final s = state;
    if (s is! FillTheBlankLoaded) return;
    if (s.answerStatus != AnswerStatus.playing) return;

    final isCorrect = s.currentItem.matches(event.typed);

    emit(
      s.copyWith(
        submittedLetters: List<String>.from(event.typed),
        answerStatus: isCorrect ? AnswerStatus.correct : AnswerStatus.wrong,
        correctAnswers: isCorrect ? s.correctAnswers + 1 : s.correctAnswers,
        animationKey: _newKey,
      ),
    );

    if (isCorrect) {
      // Sound the win first, then bring the mic in — the screen eases it into
      // the option buttons' place and waits for the child to read the word.
      await SoundService.playAndWait('assets/sounds/correct.mp3');
      if (isClosed) return;
      add(RevealFillTheBlankMic());
      // The mic arrives dimmed and stays that way through the prompt, so the
      // child hears what to do before they can tap it.
      await SoundService.playAndWait('assets/sounds/tap-to-say-the-word.mp3');
      if (isClosed) return;
      await Future.delayed(const Duration(milliseconds: 300));
      if (!isClosed) add(EnableFillTheBlankMic());
    } else {
      SoundService.play('assets/sounds/wrong-answer.mp3');
      await Future.delayed(const Duration(milliseconds: 1200));
      if (!isClosed) add(RetryQuestion());
    }
  }

  void _onRevealMic(
    RevealFillTheBlankMic event,
    Emitter<FillTheBlankState> emit,
  ) {
    final s = state;
    if (s is! FillTheBlankLoaded) return;
    // The question can have moved on while the sound played.
    if (s.answerStatus != AnswerStatus.correct || s.micRevealed) return;
    emit(s.copyWith(micRevealed: true, micPrompting: true));
  }

  void _onEnableMic(
    EnableFillTheBlankMic event,
    Emitter<FillTheBlankState> emit,
  ) {
    final s = state;
    if (s is! FillTheBlankLoaded) return;
    // Retry / next question clear both flags, so this can't hand back a mic
    // belonging to a question that has already moved on.
    if (s.answerStatus != AnswerStatus.correct) return;
    if (!s.micRevealed || !s.micPrompting) return;
    emit(s.copyWith(micPrompting: false));
  }

  Future<void> _onStartListening(
    StartFillTheBlankListening event,
    Emitter<FillTheBlankState> emit,
  ) async {
    final s = state;
    if (s is! FillTheBlankLoaded) return;
    if (s.answerStatus != AnswerStatus.correct) return;
    if (s.micPrompting) return;
    if (s.micState != FillTheBlankMicState.idle || s.speechDone) return;

    emit(s.copyWith(micState: FillTheBlankMicState.listening));

    try {
      await _speechEvalService.startRecording();
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error starting fill_the_blank recording',
      );
      // The answer was already right, so a mic failure shouldn't trap the
      // child here — let the screen celebrate and move on.
      emit(
        s.copyWith(
          micState: FillTheBlankMicState.idle,
          speechDone: true,
        ),
      );
    }
  }

  Future<void> _onStopListening(
    StopFillTheBlankListening event,
    Emitter<FillTheBlankState> emit,
  ) async {
    final s = state;
    if (s is! FillTheBlankLoaded) return;
    if (s.micState != FillTheBlankMicState.listening) return;

    emit(s.copyWith(micState: FillTheBlankMicState.processing));

    try {
      final result = await _speechEvalService.stopRecordingAndEvaluate(
        s.currentItem.speechRefText,
      );
      emit(
        s.copyWith(
          micState: FillTheBlankMicState.idle,
          speechDone: true,
          speechResult: result,
          userAnswer: s.currentItem.speechRefText,
        ),
      );
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error evaluating fill_the_blank recording',
      );
      emit(
        s.copyWith(
          micState: FillTheBlankMicState.idle,
          speechDone: true,
        ),
      );
    }
  }

  void _onRetryQuestion(
    RetryQuestion event,
    Emitter<FillTheBlankState> emit,
  ) {
    final s = state;
    if (s is! FillTheBlankLoaded) return;

    emit(
      s.copyWith(
        submittedLetters: const [],
        answerStatus: AnswerStatus.playing,
        inputRevision: s.inputRevision + 1,
        animationKey: _newKey,
        micState: FillTheBlankMicState.idle,
        micRevealed: false,
        micPrompting: false,
        speechDone: false,
        clearSpeech: true,
      ),
    );
  }

  Future<void> _onNextQuestion(
    NextQuestion event,
    Emitter<FillTheBlankState> emit,
  ) async {
    final s = state;
    if (s is! FillTheBlankLoaded) return;

    if (_isMixMode && s.items.length <= 1) {
      emit(
        FillTheBlankCompleted(
          totalQuestions: s.items.length,
          correctAnswers: s.correctAnswers,
        ),
      );
      return;
    }

    final nextIndex = s.currentItemIndex + 1;
    if (nextIndex >= s.items.length) {
      emit(
        FillTheBlankCompleted(
          totalQuestions: s.items.length,
          correctAnswers: s.correctAnswers,
        ),
      );
      return;
    }

    final nextItem = s.items[nextIndex];
    emit(
      s.copyWith(
        currentItemIndex: nextIndex,
        currentItem: nextItem,
        answerStatus: AnswerStatus.playing,
        choices: nextItem.buildChoices(pickWrongLetter(nextItem.answers)),
        submittedLetters: const [],
        inputRevision: s.inputRevision + 1,
        animationKey: _newKey,
        micState: FillTheBlankMicState.idle,
        micRevealed: false,
        micPrompting: false,
        speechDone: false,
        clearSpeech: true,
      ),
    );
  }

  @override
  Future<void> close() async {
    await _speechEvalService.dispose();
    return super.close();
  }
}
