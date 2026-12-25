import 'package:mingo_games/core/constants/game_constants.dart';
import 'package:mingo_games/features/mix_mode/widgets/mix_mode_game_widget_factory.dart';
import 'package:mingo_games/features/listen_and_repeat/view/listen_and_repeat_screen.dart';
import 'package:mingo_games/features/look_listen_write/view/look_listen_write_screen.dart';
import 'package:mingo_games/features/match_the_picture/view/match_the_picture_screen.dart';
import 'package:mingo_games/features/spot_the_difference/view/spot_the_difference_screen.dart';
import 'package:mingo_games/features/translateGame/view/translateGame_screen.dart';
import 'package:mingo_games/features/listen_and_build_sentence/view/listen_and_build_sentence_screen.dart';
import 'package:mingo_games/features/wordgame/view/wordgame_screen.dart';
import 'package:mingo_games/features/match_the_shadow/view/match_the_shadow_screen.dart';
import 'package:mingo_games/features/find_my_name/view/find_my_name_screen.dart';
import 'package:mingo_games/features/lets_count/view/lets_count_screen.dart';
import 'package:mingo_games/features/complete_the_sentence/view/complete_the_sentence_screen.dart';
import 'package:mingo_games/features/say_the_sentence/view/say_the_sentence_screen.dart';
import 'package:mingo_games/features/say_the_word/view/say_the_word_screen.dart';
import 'package:mingo_games/features/spin_the_wheel/view/spin_the_wheel_screen.dart';
import 'package:mingo_games/features/find_and_circle/view/find_and_circle_screen.dart';
import 'package:mingo_games/features/listen_and_circle/view/listen_and_circle_screen.dart';
import 'package:mingo_games/features/look_and_say/view/look_and_say_screen.dart';
import 'package:mingo_games/features/point_and_say/view/point_and_say_screen.dart';
import 'package:mingo_games/features/look_listen_and_trace/view/look_listen_and_trace_screen.dart';
import 'package:mingo_games/features/answer_the_question/view/answer_the_question_screen.dart';
import 'package:mingo_games/features/listen_and_tick_or_cross/view/listen_and_tick_or_cross_screen.dart';
import 'package:mingo_games/features/listen_and_tick_the_correct_picture/view/listen_and_tick_the_correct_picture_screen.dart';
import 'package:mingo_games/features/listen_the_sentence_and_tick_the_correct_picture/view/listen_the_sentence_and_tick_the_correct_picture_screen.dart';
import 'package:mingo_games/features/read_and_match/view/read_and_match_screen.dart';
import 'package:mingo_games/features/read_and_tick_or_cross/view/read_and_tick_or_cross_screen.dart';
import 'package:mingo_games/features/game_p2/view/game_p2_screen.dart';
import 'package:mingo_games/features/fill_the_blank/view/fill_the_blank_screen.dart';
import 'package:mingo_games/features/say_this_or_that/view/say_this_or_that_screen.dart';
import 'package:mingo_games/features/write_and_spell_the_letter/view/write_and_spell_screen.dart';
import 'package:flutter/material.dart';

typedef GameScreenConstructor =
    Widget Function({
      Key? key,
      Map<String, dynamic>? gameData,
      VoidCallback? onComplete,
      bool hideAppBar,
      bool isVisible,
    });

class MixModeSetup {
  static void _regAll(Map<GameConfig, GameScreenConstructor> games) {
    games.forEach((config, constructor) {
      MixModeGameWidgetFactory.registerFeature(
        config.aliases,
        (segment, onComplete, onScoreResult, keyStr, isVisible) => constructor(
          key: ValueKey('${config.code}-$keyStr'),
          gameData: segment.metadata,
          onComplete: onComplete,
          hideAppBar: true,
          isVisible: isVisible,
        ),
      );
    });
  }

  static void _regSpeechGames() {
    MixModeGameWidgetFactory.registerFeature(
      GameRegistry.completeTheSentence.aliases,
      (segment, onComplete, onScoreResult, keyStr, isVisible) =>
          CompleteTheSentenceScreen(
            key: ValueKey('${GameRegistry.completeTheSentence.code}-$keyStr'),
            gameData: segment.metadata,
            onComplete: onComplete,
            onScoreResult: onScoreResult,
            hideAppBar: true,
            isVisible: isVisible,
          ),
    );
    MixModeGameWidgetFactory.registerFeature(
      GameRegistry.answerTheQuestion.aliases,
      (segment, onComplete, onScoreResult, keyStr, isVisible) =>
          AnswerTheQuestionScreen(
            key: ValueKey('${GameRegistry.answerTheQuestion.code}-$keyStr'),
            gameData: segment.metadata,
            onComplete: onComplete,
            onScoreResult: onScoreResult,
            hideAppBar: true,
            isVisible: isVisible,
          ),
    );
    MixModeGameWidgetFactory.registerFeature(
      GameRegistry.lookAndSay.aliases,
      (segment, onComplete, onScoreResult, keyStr, isVisible) =>
          LookAndSayScreen(
            key: ValueKey('${GameRegistry.lookAndSay.code}-$keyStr'),
            gameData: segment.metadata,
            onComplete: onComplete,
            onScoreResult: onScoreResult,
            hideAppBar: true,
            isVisible: isVisible,
          ),
    );
    MixModeGameWidgetFactory.registerFeature(
      GameRegistry.sayTheSentence.aliases,
      (segment, onComplete, onScoreResult, keyStr, isVisible) =>
          SayTheSentenceScreen(
            key: ValueKey('${GameRegistry.sayTheSentence.code}-$keyStr'),
            gameData: segment.metadata,
            onComplete: onComplete,
            onScoreResult: onScoreResult,
            hideAppBar: true,
            isVisible: isVisible,
          ),
    );
    MixModeGameWidgetFactory.registerFeature(
      GameRegistry.sayTheWord.aliases,
      (segment, onComplete, onScoreResult, keyStr, isVisible) =>
          SayTheWordScreen(
            key: ValueKey('${GameRegistry.sayTheWord.code}-$keyStr'),
            gameData: segment.metadata,
            onComplete: onComplete,
            onScoreResult: onScoreResult,
            hideAppBar: true,
            isVisible: isVisible,
          ),
    );
    // The wheel opens speak sub-games and reports ONE aggregated result, so it
    // needs onScoreResult wired (unlike the plain _regAll registrations which
    // drop it). This saves the whole wheel under its single gameItemId.
    MixModeGameWidgetFactory.registerFeature(
      GameRegistry.spinTheWheel.aliases,
      (segment, onComplete, onScoreResult, keyStr, isVisible) =>
          SpinTheWheelScreen(
            key: ValueKey('${GameRegistry.spinTheWheel.code}-$keyStr'),
            gameData: segment.metadata,
            onComplete: onComplete,
            onScoreResult: onScoreResult,
            hideAppBar: true,
            isVisible: isVisible,
          ),
    );
    MixModeGameWidgetFactory.registerFeature(
      GameRegistry.findAndCircle.aliases,
      (segment, onComplete, onScoreResult, keyStr, isVisible) =>
          FindAndCircleScreen(
            key: ValueKey('${GameRegistry.findAndCircle.code}-$keyStr'),
            gameData: segment.metadata,
            onComplete: onComplete,
            onScoreResult: onScoreResult,
            hideAppBar: true,
            isVisible: isVisible,
          ),
    );
    MixModeGameWidgetFactory.registerFeature(
      GameRegistry.listenAndCircle.aliases,
      (segment, onComplete, onScoreResult, keyStr, isVisible) =>
          ListenAndCircleScreen(
            key: ValueKey('${GameRegistry.listenAndCircle.code}-$keyStr'),
            gameData: segment.metadata,
            onComplete: onComplete,
            onScoreResult: onScoreResult,
            hideAppBar: true,
            isVisible: isVisible,
          ),
    );
    // Fill the Blank ends each word with the child reading it into the mic, so
    // it reports a speech score like the other speak games.
    MixModeGameWidgetFactory.registerFeature(
      GameRegistry.fillTheBlank.aliases,
      (segment, onComplete, onScoreResult, keyStr, isVisible) =>
          FillTheBlankScreen(
            key: ValueKey('${GameRegistry.fillTheBlank.code}-$keyStr'),
            gameData: segment.metadata,
            onComplete: onComplete,
            onScoreResult: onScoreResult,
            hideAppBar: true,
            isVisible: isVisible,
          ),
    );
    MixModeGameWidgetFactory.registerFeature(
      GameRegistry.pointAndSay.aliases,
      (segment, onComplete, onScoreResult, keyStr, isVisible) =>
          PointAndSayScreen(
            key: ValueKey('${GameRegistry.pointAndSay.code}-$keyStr'),
            gameData: segment.metadata,
            onComplete: onComplete,
            onScoreResult: onScoreResult,
            hideAppBar: true,
            isVisible: isVisible,
          ),
    );
    MixModeGameWidgetFactory.registerFeature(
      GameRegistry.sayThisOrThat.aliases,
      (segment, onComplete, onScoreResult, keyStr, isVisible) =>
          SayThisOrThatScreen(
            key: ValueKey('${GameRegistry.sayThisOrThat.code}-$keyStr'),
            gameData: segment.metadata,
            onComplete: onComplete,
            onScoreResult: onScoreResult,
            hideAppBar: true,
            isVisible: isVisible,
          ),
    );
    MixModeGameWidgetFactory.registerFeature(
      GameRegistry.writeAndSpellTheLetter.aliases,
      (segment, onComplete, onScoreResult, keyStr, isVisible) =>
          WriteAndSpellScreen(
            key: ValueKey(
              '${GameRegistry.writeAndSpellTheLetter.code}-$keyStr',
            ),
            gameData: segment.metadata,
            onComplete: onComplete,
            onScoreResult: onScoreResult,
            hideAppBar: true,
            isVisible: isVisible,
          ),
    );
  }

  static void initialize() {
    _regAll({
      GameRegistry.wordScramble: WordGameScreen.new,
      GameRegistry.spotTheDifference: SpotTheDifferenceScreen.new,
      GameRegistry.matchThePicture: MatchThePictureScreen.new,
      GameRegistry.translateGame: TranslateGameScreen.new,
      GameRegistry.matchTheShadow: MatchTheShadowScreen.new,
      GameRegistry.findMyName: FindMyNameScreen.new,
      GameRegistry.letsCount: LetsCountScreen.new,
      GameRegistry.completeTheSentence: CompleteTheSentenceScreen.new,
      GameRegistry.lookListenWrite: LookListenWriteScreen.new,
      GameRegistry.listenAndRepeat: ListenAndRepeatScreen.new,
      GameRegistry.sayTheWord: SayTheWordScreen.new,
      GameRegistry.lookAndSay: LookAndSayScreen.new,
      GameRegistry.pointAndSay: PointAndSayScreen.new,
      GameRegistry.readAndMatch: ReadAndMatchScreen.new,
      GameRegistry.sayTheSentence: SayTheSentenceScreen.new,
      GameRegistry.listenAndTickOrCross: ListenAndTickOrCrossScreen.new,
      GameRegistry.listenAndTickTheCorrectPicture:
          ListenAndTickTheCorrectPictureScreen.new,
      GameRegistry.listenTheSentenceAndTickTheCorrectPicture:
          ListenTheSentenceAndTickTheCorrectPictureScreen.new,
      GameRegistry.listenAndBuildSentence: ListenAndBuildSentenceScreen.new,
      GameRegistry.lookListenAndTrace: LookListenAndTraceScreen.new,
      GameRegistry.gameP2: GameP2Screen.new,
      GameRegistry.readAndTickOrCross: ReadAndTickOrCrossScreen.new,
      GameRegistry.answerTheQuestion: AnswerTheQuestionScreen.new,
    });
    _regSpeechGames();
  }
}
