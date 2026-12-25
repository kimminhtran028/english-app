import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

class AudioService {
  static final AudioService _instance = AudioService._internal();
  factory AudioService() => _instance;
  AudioService._internal();

  late AudioPlayer _correctPlayer;
  late AudioPlayer _wrongPlayer;
  AudioPlayer? _questionPlayer;
  bool _soundsPreloaded = false;
  int _clientCount = 0;
  bool _initialized = false;

  bool get soundsPreloaded => _soundsPreloaded;

  Future<void> initialize() async {
    _clientCount++;
    if (_initialized) return;
    _correctPlayer = AudioPlayer();
    _wrongPlayer = AudioPlayer();
    await _preloadSounds();
    _initialized = true;
  }

  Future<void> _preloadSounds() async {
    try {
      await _correctPlayer.setPlayerMode(PlayerMode.mediaPlayer);
      await _wrongPlayer.setPlayerMode(PlayerMode.mediaPlayer);
      await _correctPlayer.setReleaseMode(ReleaseMode.stop);
      await _wrongPlayer.setReleaseMode(ReleaseMode.stop);
      await _correctPlayer.setSource(AssetSource('sounds/correct.mp3'));
      await _wrongPlayer.setSource(AssetSource('sounds/wrong-answer.mp3'));
      await _correctPlayer.stop();
      await _wrongPlayer.stop();
      _soundsPreloaded = true;
    } catch (e) {
      debugPrint('LetsCountAudioService preload error: $e');
    }
  }

  Future<void> playCorrectSound() async {
    await _playSound(true, waitForComplete: true);
  }

  Future<void> playWrongSound() async {
    await _playSound(false);
  }

  Future<void> playQuestionAudio(String? url) async {
    if (url == null || url.isEmpty) return;
    _questionPlayer ??= AudioPlayer();
    final player = _questionPlayer!;

    try {
      await player.stop();
    } catch (_) {
      _questionPlayer = AudioPlayer();
    }

    final completer = Completer<void>();
    StreamSubscription<void>? sub;

    try {
      final activePlayer = _questionPlayer!;
      sub = activePlayer.onPlayerComplete.listen((event) {
        if (!completer.isCompleted) {
          completer.complete();
        }
      });

      await activePlayer.setPlayerMode(PlayerMode.mediaPlayer);
      await activePlayer.setReleaseMode(ReleaseMode.stop);
      await activePlayer.play(UrlSource(url));

      await completer.future.timeout(
        const Duration(seconds: 10),
        onTimeout: () {
          if (!completer.isCompleted) completer.complete();
        },
      );
    } catch (e) {
      if (!completer.isCompleted) completer.complete();
      debugPrint('LetsCountAudioService question audio error: $e');
    } finally {
      await sub?.cancel();
    }
  }

  Future<void> _playSound(
    bool isCorrect, {
    bool waitForComplete = false,
  }) async {
    if (!_initialized) return;
    final player = isCorrect ? _correctPlayer : _wrongPlayer;
    final source = AssetSource(
      isCorrect ? 'sounds/correct.mp3' : 'sounds/wrong-answer.mp3',
    );

    StreamSubscription<void>? sub;
    final completer = Completer<void>();
    try {
      player.stop();
      if (waitForComplete) {
        sub = player.onPlayerComplete.listen((_) {
          if (!completer.isCompleted) completer.complete();
        });
      }
      await player.play(source);
      if (waitForComplete) {
        await completer.future.timeout(
          const Duration(seconds: 3),
          onTimeout: () {
            if (!completer.isCompleted) completer.complete();
          },
        );
      }
    } catch (e) {
      if (!completer.isCompleted) completer.complete();
      debugPrint('LetsCountAudioService sound error: $e');
    } finally {
      await sub?.cancel();
    }
  }

  Future<void> stopAll() async {
    if (!_initialized) return;
    try {
      await _correctPlayer.stop();
    } catch (_) {}
    try {
      await _wrongPlayer.stop();
    } catch (_) {}
    try {
      await _questionPlayer?.stop();
    } catch (_) {}
  }

  void dispose() {
    if (_clientCount > 0) {
      _clientCount--;
    }
    if (_clientCount > 0 || !_initialized) return;

    try {
      _correctPlayer.stop();
    } catch (_) {}
    try {
      _wrongPlayer.stop();
    } catch (_) {}
    try {
      _questionPlayer?.stop();
    } catch (_) {}
    try {
      _correctPlayer.dispose();
    } catch (_) {}
    try {
      _wrongPlayer.dispose();
    } catch (_) {}
    try {
      _questionPlayer?.dispose();
    } catch (_) {}
    _questionPlayer = null;
    _initialized = false;
    _soundsPreloaded = false;
  }
}
