class GameConfig {
  final int id;
  final String code;
  final String route;
  final String assetIcon;
  final String displayName;

  const GameConfig({
    required this.id,
    required this.code,
    required this.route,
    required this.assetIcon,
    required this.displayName,
  });

  /// Get list of aliases useful for registry matching (IDs or codes)
  List<dynamic> get aliases => [id, code];
}

class GameRegistry {
  static const wordScramble = GameConfig(
    id: 1,
    code: 'word-scramble',
    route: '/words-game',
    assetIcon: 'assets/images/home/words-scramble.png',
    displayName: 'Word Scramble',
  );

  static const spotTheDifference = GameConfig(
    id: 2,
    code: 'spot-the-difference',
    route: '/spot-the-difference',
    assetIcon: 'assets/images/home/spot-the-difference.png',
    displayName: 'Spot the Difference',
  );

  static const matchThePicture = GameConfig(
    id: 3,
    code: 'match-the-picture',
    route: '/match-the-picture',
    assetIcon: 'assets/images/home/match-the-picture.png',
    displayName: 'Match the Picture',
  );

  static const translateGame = GameConfig(
    id: 4,
    code: 'translate-game',
    route: '/translate-game',
    assetIcon: 'assets/images/home/arrange-the-words.png',
    displayName: 'Translate Game',
  );

  static const matchTheShadow = GameConfig(
    id: 5,
    code: 'match-the-shadow',
    route: '/match-the-shadow',
    assetIcon: 'assets/images/home/match-the-shadow.png',
    displayName: 'Match the Shadow',
  );

  static const findMyName = GameConfig(
    id: 6,
    code: 'find-my-name',
    route: '/find-my-name',
    assetIcon: 'assets/images/home/find-my-name.png',
    displayName: 'Find My Name',
  );

  static const letsCount = GameConfig(
    id: 7,
    code: 'lets-count',
    route: '/lets-count',
    assetIcon: 'assets/images/home/lets-count.png',
    displayName: 'Let\'s Count',
  );

  static const shadowMemory = GameConfig(
    id: 8,
    code: 'shadow-memory',
    route: '/shadow-memory',
    assetIcon: 'assets/images/home/shadow-memory.png',
    displayName: 'Shadow Memory',
  );

  static const completeTheSentence = GameConfig(
    id: 9,
    code: 'complete-the-sentence',
    route: '/complete-the-sentence',
    assetIcon: 'assets/images/home/complete-the-sentence.png',
    displayName: 'Complete the Sentence',
  );

  static const lookListenWrite = GameConfig(
    id: 10,
    code: 'look-listen-write',
    route: '/look-listen-write',
    assetIcon: 'assets/images/home/look-listen-and-write.png',
    displayName: 'Look, Listen, Write',
  );

  static const listenAndRepeat = GameConfig(
    id: 11,
    code: 'listen-and-repeat',
    route: '/listen_and_repeat', // Using 11 based on MixMode
    assetIcon: 'assets/images/home/listen-and-repeat.png',
    displayName: 'Listen and Repeat',
  );

  static const sayTheWord = GameConfig(
    id: 12,
    code: 'say-the-word',
    route: '/say-the-word',
    assetIcon: 'assets/images/home/say-the-word.png',
    displayName: 'Say the Word',
  );

  static const lookAndSay = GameConfig(
    id: 13,
    code: 'look-and-say',
    route: '/look-and-say',
    assetIcon: 'assets/images/home/look-and-say.png',
    displayName: 'Look and Say',
  );

  static const readAndMatch = GameConfig(
    id: 14,
    code: 'read-and-match',
    route: '/read-and-match',
    assetIcon: 'assets/images/home/read-and-match.png',
    displayName: 'Read and Match',
  );

  static const sayTheSentence = GameConfig(
    id: 15,
    code: 'say-the-sentence',
    route: '/say-the-sentence',
    assetIcon: 'assets/images/home/say-the-sentence.png',
    displayName: 'Say the Sentence',
  );

  static const listenAndTickOrCross = GameConfig(
    id: 16,
    code: 'listen-and-tick-or-cross',
    route: '/listen-and-tick-or-cross',
    assetIcon: 'assets/images/home/listen-and-tick-or-cross.png',
    displayName: 'Listen and Tick or Cross',
  );

  static const listenAndTickTheCorrectPicture = GameConfig(
    id: 18,
    code: 'listen-and-tick-the-correct-picture',
    route: '/listen-and-tick-the-correct-picture',
    assetIcon: 'assets/images/home/listen-and-tick1.png',
    displayName: 'Listen & Tick Correct Picture',
  );

  static const listenTheSentenceAndTickTheCorrectPicture = GameConfig(
    id: 19,
    code: 'listen-the-sentence-and-tick-the-picture',
    route: '/listen-the-sentence-and-tick-the-correct-picture',
    assetIcon: 'assets/images/home/listen-and-tick2.png',
    displayName: 'Listen Sentence & Tick Picture',
  );

  static const listenAndBuildSentence = GameConfig(
    id: 20,
    code: 'listen-and-build-sentence',
    route: '/listen-and-build-sentence',
    assetIcon: 'assets/images/home/listen-and-build-a-sentence.png',
    displayName: 'Listen and Build Sentence',
  );

  static const lookListenAndTrace = GameConfig(
    id: 21,
    code: 'look-listen-and-trace',
    route: '/look-listen-and-trace',
    assetIcon: 'assets/images/home/look-listen-and-trace.png',
    displayName: 'Look, Listen and Trace',
  );

  static const gameP2 = GameConfig(
    id: 22,
    code: 'game-p2',
    route: '/game-p2',
    assetIcon: 'assets/images/home/game-p2.png',
    displayName: 'Game P2',
  );

  static const readAndTickOrCross = GameConfig(
    id: 23,
    code: 'read-and-tick-or-cross',
    route: '/read-and-tick-or-cross',
    assetIcon: 'assets/images/home/read-and-tick-or-cross.png',
    displayName: 'Read and Tick or Cross',
  );

  static const answerTheQuestion = GameConfig(
    id: 24,
    code: 'answer-the-question',
    route: '/answer-the-question',
    assetIcon: 'assets/images/home/answer-the-question.png',
    displayName: 'Answer the Question',
  );

  static const spinTheWheel = GameConfig(
    id: 25,
    code: 'spin-the-wheel',
    route: '/spin-the-wheel',
    assetIcon: 'assets/images/spin-the-wheel.png',
    displayName: 'Spin the Wheel',
  );

  static const findAndCircle = GameConfig(
    id: 26,
    code: 'find-and-circle',
    route: '/find-and-circle',
    assetIcon: 'assets/images/home/find-my-name.png',
    displayName: 'Find and Circle',
  );

  static const listenAndCircle = GameConfig(
    id: 27,
    code: 'listen-and-circle',
    route: '/listen-and-circle',
    assetIcon: 'assets/images/home/listen-and-tick1.png',
    displayName: 'Listen and Circle',
  );

  static const pointAndSay = GameConfig(
    id: 28,
    code: 'point-and-say',
    route: '/point-and-say',
    assetIcon: 'assets/images/home/look-and-say.png',
    displayName: 'Point and Say',
  );

  static const fillTheBlank = GameConfig(
    id: 29,
    code: 'write-to-fill-the-blank',
    route: '/write-to-fill-the-blank',
    assetIcon: 'assets/images/home/look-listen-and-write.png',
    displayName: 'Write to Fill the Blank',
  );

  static const sayThisOrThat = GameConfig(
    id: 30,
    code: 'say-this-or-that',
    route: '/say-this-or-that',
    assetIcon: 'assets/images/home/look-and-say.png',
    displayName: 'Say This or That',
  );

  static const writeAndSpellTheLetter = GameConfig(
    id: 31,
    code: 'write-and-spell-the-letter',
    route: '/write-and-spell-the-letter',
    assetIcon: 'assets/images/home/look-listen-and-trace.png',
    displayName: 'Write and Spell the Letter',
  );

  static const flashcard = GameConfig(
    id: 32,
    code: 'flashcard',
    route: '/flashcard-player',
    assetIcon: 'assets/images/flashcard.svg',
    displayName: 'Flashcard',
  );

  static final List<GameConfig> all = [
    wordScramble,
    spotTheDifference,
    matchThePicture,
    translateGame,
    matchTheShadow,
    findMyName,
    letsCount,
    shadowMemory,
    completeTheSentence,
    lookListenWrite,
    listenAndRepeat,
    sayTheWord,
    lookAndSay,
    readAndMatch,
    sayTheSentence,
    listenAndTickOrCross,
    listenAndTickTheCorrectPicture,
    listenTheSentenceAndTickTheCorrectPicture,
    listenAndBuildSentence,
    lookListenAndTrace,
    gameP2,
    readAndTickOrCross,
    answerTheQuestion,
    spinTheWheel,
    findAndCircle,
    listenAndCircle,
    pointAndSay,
    fillTheBlank,
    sayThisOrThat,
    writeAndSpellTheLetter,
    flashcard,
  ];

  static GameConfig? findByRoute(String route) {
    try {
      return all.firstWhere((game) => game.route == route);
    } catch (_) {
      return null;
    }
  }

  static GameConfig? findById(int id) {
    try {
      return all.firstWhere((game) => game.id == id);
    } catch (_) {
      return null;
    }
  }

  static GameConfig? findByCode(String code) {
    try {
      final normalized = code.toLowerCase();
      return all.firstWhere((game) => game.code.toLowerCase() == normalized);
    } catch (_) {
      return null;
    }
  }
}
