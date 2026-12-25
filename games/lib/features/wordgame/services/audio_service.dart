import 'package:audioplayers/audioplayers.dart';

class WordGameAudioService {
  static final WordGameAudioService _instance =
      WordGameAudioService._internal();
  factory WordGameAudioService() => _instance;
  WordGameAudioService._internal();

  late AudioPlayer _correctPlayer;
  late AudioPlayer _wrongPlayer;
  late AudioPlayer _dropPlayer;
  bool _soundsPreloaded = false;
  bool _initialized = false;
  bool _disposed = false;

  bool get soundsPreloaded => _soundsPreloaded;

  Future<void> initialize() async {
    if (_initialized && !_disposed) return;
    _correctPlayer = AudioPlayer();
    _wrongPlayer = AudioPlayer();
    _dropPlayer = AudioPlayer();
    await _preloadSounds();
    _initialized = true;
    _disposed = false;
  }

  Future<void> _preloadSounds() async {
    try {
      // Use mediaPlayer for MP3 on Android for better codec support
      await _correctPlayer.setPlayerMode(PlayerMode.mediaPlayer);
      await _wrongPlayer.setPlayerMode(PlayerMode.mediaPlayer);
      await _dropPlayer.setPlayerMode(PlayerMode.lowLatency);

      await _correctPlayer.setReleaseMode(ReleaseMode.stop);
      await _wrongPlayer.setReleaseMode(ReleaseMode.stop);
      await _dropPlayer.setReleaseMode(ReleaseMode.stop);

      // Optionally warm up by setting sources once
      await _correctPlayer.setSource(AssetSource('sounds/correct.mp3'));
      await _wrongPlayer.setSource(AssetSource('sounds/wrong-answer.mp3'));
      await _dropPlayer.setSource(AssetSource('sounds/.drop_trimmed.wav'));

      await _correctPlayer.stop();
      await _wrongPlayer.stop();
      await _dropPlayer.stop();

      _soundsPreloaded = true;
    } catch (e) {
      // ignore
    }
  }

  Future<void> playCorrectSound() async {
    await _playSound(true, false);
  }

  Future<void> playWrongSound() async {
    await _playSound(false, false);
  }

  Future<void> playDropSound() async {
    await _playSound(false, true);
  }

  // Play word audio from URL (from API)
  Future<void> playWordAudio(String audioUrl) async {
    try {
      final AudioPlayer player = AudioPlayer();
      await player.setPlayerMode(PlayerMode.mediaPlayer);
      await player.setReleaseMode(ReleaseMode.stop);
      await player.play(UrlSource(audioUrl));
      await player.onPlayerComplete.first; // Wait for completion
      await player.dispose();
    } catch (e) {
      throw Exception('Failed to play audio from URL: $e');
    }
  }

  Future<void> _playSound(bool isCorrect, bool isDrop) async {
    // Re-initialize if disposed
    if (_disposed) {
      await initialize();
    }

    AudioPlayer player;
    String soundFile;

    if (isDrop) {
      player = _dropPlayer;
      soundFile = 'sounds/drop_trimmed.wav';
    } else if (isCorrect) {
      player = _correctPlayer;
      soundFile = 'sounds/correct.mp3';
    } else {
      player = _wrongPlayer;
      soundFile = 'sounds/wrong-answer.mp3';
    }

    try {
      player.stop();
      await player.play(AssetSource(soundFile));
    } catch (_) {}
  }

  void dispose() {
    if (_initialized && !_disposed) {
      _correctPlayer.dispose();
      _wrongPlayer.dispose();
      _dropPlayer.dispose();
      _disposed = true;
      _initialized = false;
    }
  }
}
