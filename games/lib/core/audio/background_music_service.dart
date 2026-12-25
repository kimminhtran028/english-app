import 'dart:async';

import 'package:audioplayers/audioplayers.dart';


class BackgroundMusicService {
  static final BackgroundMusicService _instance =
      BackgroundMusicService._internal();

  factory BackgroundMusicService() {
    return _instance;
  }

  BackgroundMusicService._internal();

  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isPlaying = false;
  bool _isPausedByGame = false;
  bool _isPausedByLifecycle = false;
  bool _isInitialized = false;
  bool _isInitializing = false;
  bool _pendingChooseProfileSound = false;

  Future<void> initialize() async {
    if (_isInitialized || _isInitializing) return;
    _isInitializing = true;
    try {
      await _audioPlayer.setReleaseMode(ReleaseMode.loop);
      await _audioPlayer.setSource(AssetSource('sounds/cute-happy-kids.mp3'));
      await _audioPlayer.setVolume(0.15);
      _isInitialized = true;
    } finally {
      _isInitializing = false;
    }
  }

  Future<void> play() async {
    if (!_isInitialized) {
      await initialize();
    }

    if (_isPlaying || _audioPlayer.state == PlayerState.playing) {
      _isPlaying = true;
      _isPausedByGame = false;
      _isPausedByLifecycle = false;
      return;
    }
    try {
      await _audioPlayer.seek(Duration.zero);
      await _audioPlayer.resume();

      _isPlaying = true;
      _isPausedByGame = false;
      _isPausedByLifecycle = false;
    } catch (e) {
      // print('Error playing background music: $e');
      // Retry setSource if resume failed (e.g. invalid state)
      try {
        await _audioPlayer.stop(); // reset player to idle before setSource
        await _audioPlayer.setSource(AssetSource('sounds/cute-happy-kids.mp3'));
        _isInitialized = true;
        await _audioPlayer.resume();
        _isPlaying = true;
        _isPausedByGame = false;
        _isPausedByLifecycle = false;
      } catch (e2) {
        // print('Error retrying background music: $e2');
      }
    }
  }

  Future<void> pause() async {
    if (!_isPlaying && _audioPlayer.state != PlayerState.playing) return;
    try {
      await _audioPlayer.pause();
      _isPlaying = false;
    } catch (e) {
      // print('Error pausing background music: $e');
    }
  }

  /// Pauses music specifically because a game started
  Future<void> pauseForGame() async {
    if (_isPlaying || _audioPlayer.state == PlayerState.playing) {
      await pause();
      _isPausedByGame = true;
    }
  }

  /// Resumes music if it was paused by a game
  Future<void> resumeFromGame() async {
    if (_isPausedByGame) {
      await play();
    }
  }

  /// Pauses music when the app moves to background.
  Future<void> pauseForLifecycle() async {
    final wasPlaying = _isPlaying || _audioPlayer.state == PlayerState.playing;
    if (!wasPlaying) return;

    await pause();
    _isPausedByLifecycle = true;
  }

  /// Resumes music after returning from background only if it was playing before.
  Future<void> resumeFromLifecycle() async {
    if (!_isPausedByLifecycle) return;

    await play();
  }

  /// Marks that choose-profile sound should play on the next mix mode render.
  /// Only scheduled when the profile still has its full session time —
  /// re-entering mid-session (some play time already used) stays silent.
  /// Callers activate the profile first, so [DailyUsageTimer.elapsedSeconds]
  /// already reflects the selected profile's persisted session state.
  void scheduleChooseProfileSound() {
    _pendingChooseProfileSound = true;
  }

  /// Called from MainScaffold after first frame — plays choose-profile sound if scheduled.
  /// Flow: pause bg → play sound → wait → 1s delay → resume bg.
  Future<void> playScheduledChooseProfileSound() async {
    if (!_pendingChooseProfileSound) return;
    _pendingChooseProfileSound = false;

    final wasPlaying = _isPlaying || _audioPlayer.state == PlayerState.playing;
    if (wasPlaying) await pause();

    final player = AudioPlayer();
    try {
      final completer = Completer<void>();
      StreamSubscription? sub;
      sub = player.onPlayerStateChanged.listen((s) {
        if (s == PlayerState.completed) {
          sub?.cancel();
          completer.complete();
        }
      });
      await player.play(AssetSource('sounds/choose-profile.mp3'));
      // Timeout guards against the completer never resolving (e.g. the app
      // is backgrounded mid-sound and the player never reaches `completed`).
      await completer.future.timeout(const Duration(seconds: 10));
      await Future.delayed(const Duration(seconds: 1));
      if (wasPlaying) await play();
    } catch (_) {
      if (wasPlaying) await play();
    } finally {
      await player.dispose();
    }
  }

  Future<void> stop() async {
    try {
      await _audioPlayer.stop();
      _isPlaying = false;
      _isPausedByGame = false;
      _isPausedByLifecycle = false;
    } catch (e) {
      // print('Error stopping background music: $e');
    }
  }
}
