/// Sound asset paths for compliment audio played after correct answers.
///
/// [compliments] - 12 general compliment sounds used by all games
/// (via CongratsOverlay or direct playback).
///
/// [speechCompliments] - All 13 compliments including the pronunciation-specific
/// one (`wow_i_love_your_pronunciation`). Use ONLY in speech games:
/// Say the Sentence, Say the Word, Look and Say,
/// Complete the Sentence, Answer the Question.
class GameSoundConstants {
  GameSoundConstants._();

  static const List<String> compliments = [
    'assets/sounds/compliment/excellent.mp3',
    'assets/sounds/compliment/good_job.mp3',
    'assets/sounds/compliment/hhh_excellent.mp3',
    'assets/sounds/compliment/oh_yeah.mp3',
    'assets/sounds/compliment/oh_you_are_getting_so_good.mp3',
    'assets/sounds/compliment/perfect.mp3',
    'assets/sounds/compliment/perfect_haha.mp3',
    'assets/sounds/compliment/wow_fantastic_baby.mp3',
    'assets/sounds/compliment/yaahoooo_its_correct.mp3',
    'assets/sounds/compliment/yay_awesome.mp3',
    'assets/sounds/compliment/yay_well_done.mp3',
    'assets/sounds/compliment/yeah_wonderful.mp3',
  ];

  /// Extended list for speech evaluation games only.
  static const List<String> speechCompliments = [
    ...compliments,
    'assets/sounds/compliment/wow_i_love_your_pronunciation.mp3',
  ];
}
