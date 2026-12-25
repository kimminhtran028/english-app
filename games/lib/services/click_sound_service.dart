import 'package:audioplayers/audioplayers.dart';

class ClickSoundService {
  static final ClickSoundService _instance = ClickSoundService._internal();
  factory ClickSoundService() => _instance;
  ClickSoundService._internal();

  late AudioPlayer _clickPlayer;
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;

    try {
      _clickPlayer = AudioPlayer();
      await _clickPlayer.setPlayerMode(PlayerMode.mediaPlayer);
      await _clickPlayer.setReleaseMode(ReleaseMode.stop);
      await _clickPlayer.setSource(AssetSource('sounds/access-mix-game.mp3'));
      await _clickPlayer.stop();
      _initialized = true;
    } catch (e) {
      print('Error initializing click sound: $e');
    }
  }

  Future<void> playClick() async {
    try {
      if (!_initialized) {
        await initialize();
      }
      await _clickPlayer.stop();
      await _clickPlayer.setPlayerMode(PlayerMode.mediaPlayer);
      await _clickPlayer.play(AssetSource('sounds/access-mix-game.mp3'));
    } catch (e) {
      print('Error playing click sound: $e');
    }
  }

  void dispose() {
    if (_initialized) {
      _clickPlayer.dispose();
      _initialized = false;
    }
  }
}
