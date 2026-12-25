import 'dart:async';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:http/http.dart' as http;

class ListenAndBuildSentenceAudioService {
  static final ListenAndBuildSentenceAudioService _instance =
      ListenAndBuildSentenceAudioService._internal();

  factory ListenAndBuildSentenceAudioService() => _instance;
  ListenAndBuildSentenceAudioService._internal();

  AudioPlayer? _audioPlayer;
  bool _isInitialized = false;

  // Cache for URL accessibility tests to avoid repeated network calls
  final Map<String, bool> _urlAccessibilityCache = {};

  /// Get or create audio player instance
  AudioPlayer get _player {
    if (_audioPlayer == null) {
      _audioPlayer = AudioPlayer();
    }
    return _audioPlayer!;
  }

  /// Recreate audio player if corrupted
  Future<void> _recreatePlayer() async {
    try {
      if (_audioPlayer != null) {
        await _audioPlayer!.dispose();
      }
    } catch (e) {
      // Ignore disposal errors
    }

    _audioPlayer = AudioPlayer();

    // Reinitialize the player
    await _initializePlayer();
  }

  /// Initialize player with audio context
  Future<void> _initializePlayer() async {
    try {
      await _player.setAudioContext(
        AudioContext(
          iOS: AudioContextIOS(
            category: AVAudioSessionCategory.playback,
            options: {AVAudioSessionOptions.mixWithOthers},
          ),
          android: AudioContextAndroid(
            isSpeakerphoneOn: true,
            stayAwake: false,
            contentType: AndroidContentType.sonification,
            usageType: AndroidUsageType.game,
            audioFocus: AndroidAudioFocus.none,
          ),
        ),
      );
    } catch (e) {
      rethrow;
    }
  }

  /// Initialize the audio service
  Future<void> initialize() async {
    if (!_isInitialized) {
      await _initializePlayer();
      _isInitialized = true;
    }
  }

  /// Clear URL accessibility cache
  void clearUrlCache() {
    _urlAccessibilityCache.clear();
  }

  /// Get audio player current state
  PlayerState get currentState => _player.state;

  /// Check if the audio player is healthy and ready to use
  bool get _isPlayerHealthy {
    try {
      if (_audioPlayer == null) return false;
      // Try to access the state - this will throw if player is corrupted
      final _ = _player.state;
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Ensure player is healthy before use
  Future<void> _ensurePlayerHealth() async {
    if (!_isPlayerHealthy) {
      await _recreatePlayer();
    }
  }

  /// Play drop sound effect
  Future<void> playDropSound() async {
    try {
      await _ensurePlayerHealth();
      await _player.play(AssetSource('sounds/drop_trimmed.wav'));
    } catch (e) {
      // Fallback to haptic feedback instead of system sound
      HapticFeedback.lightImpact();
    }
  }

  /// Play correct answer sound
  Future<void> playCorrectSound() async {
    // try {
    //   await _ensurePlayerHealth();
    //   await _player.play(AssetSource('sounds/correct.mp3'));
    // } catch (e) {
    //   // Fallback to haptic feedback instead of system sound
    //   HapticFeedback.lightImpact();
    // }
  }

  /// Play wrong answer sound
  Future<void> playWrongSound() async {
    try {
      await _ensurePlayerHealth();
      await _player.play(AssetSource('sounds/wrong-answer.mp3'));
    } catch (e) {
      // Fallback to haptic feedback instead of system sound
      HapticFeedback.heavyImpact();
    }
  }

  /// Play audio from URL and wait for completion
  Future<void> playAudioAndWait(String audioUrl) async {
    await playAudio(audioUrl);
    final completer = Completer<void>();
    StreamSubscription? subscription;
    
    subscription = _player.onPlayerComplete.listen((_) {
      if (!completer.isCompleted) {
        completer.complete();
      }
      subscription?.cancel();
    });
    
    await Future.any([
      completer.future,
      Future.delayed(const Duration(seconds: 10)),
    ]);
    
    subscription.cancel();
  }

  /// Play audio from URL (for sentence pronunciation) with retry logic and player recreation
  Future<void> playAudio(String audioUrl) async {
    const int maxRetries = 2;
    int retryCount = 0;

    while (retryCount <= maxRetries) {
      try {
        // Validate URL
        final uri = Uri.tryParse(audioUrl);
        if (audioUrl.isEmpty || uri == null || !uri.hasAbsolutePath) {
          throw Exception('Invalid audio URL: $audioUrl');
        }

        // Ensure player is healthy before use
        await _ensurePlayerHealth();

        // Stop any currently playing audio first
        await _player.stop();

        // Add small delay to ensure previous audio is stopped
        await Future.delayed(const Duration(milliseconds: 100));

        // Set audio configuration for URL playback
        await _player.setVolume(1.0);
        await _player.setPlaybackRate(
          1.0,
        ); // Configure audio context for network playback
        await _player.setAudioContext(
          AudioContext(
            iOS: AudioContextIOS(
              category: AVAudioSessionCategory.playback,
              options: {},
            ),
            android: AudioContextAndroid(
              isSpeakerphoneOn: true,
              stayAwake: false,
              contentType: AndroidContentType.music,
              usageType: AndroidUsageType.media,
              audioFocus: AndroidAudioFocus.gain,
            ),
          ),
        );

        // Create URL source
        final urlSource = UrlSource(audioUrl);

        // Play the audio
        await _player.play(urlSource);

        // Wait a bit to ensure playback started
        await Future.delayed(const Duration(milliseconds: 200));

        // Check if audio is actually playing
        final state = _player.state;
        if (state == PlayerState.playing || state == PlayerState.completed) {
          return; // Success, exit the retry loop
        } else {
          throw Exception('Audio player state: $state');
        }
      } catch (e) {
        retryCount++;

        // If error suggests player is corrupted, recreate it
        if (e.toString().contains('Player has not yet been created') ||
            e.toString().contains('has already been disposed')) {
          try {
            await _recreatePlayer();
          } catch (recreateError) {
            // Ignore recreation errors
          }
        }

        if (retryCount > maxRetries) {
          throw Exception('Failed to play audio after $maxRetries retries: $e');
        }

        // Wait before retrying
        await Future.delayed(Duration(milliseconds: 300 * retryCount));
      }
    }
  }

  /// Test if audio URL is accessible with timeout
  Future<bool> testAudioUrl(String audioUrl) async {
    try {
      // Check cache first
      if (_urlAccessibilityCache.containsKey(audioUrl)) {
        return _urlAccessibilityCache[audioUrl]!;
      } // Add timeout to prevent hanging
      final response = await http
          .head(Uri.parse(audioUrl))
          .timeout(const Duration(seconds: 3));

      // Accept both 200 (OK) and 206 (Partial Content) as valid
      final isValid = response.statusCode == 200 || response.statusCode == 206;

      // Cache the result
      _urlAccessibilityCache[audioUrl] = isValid;

      return isValid;
    } catch (e) {
      return false;
    }
  }

  /// Stop any currently playing audio
  Future<void> stop() async {
    try {
      if (_isPlayerHealthy) {
        await _player.stop();
      }
    } catch (e) {
      // If stop fails, recreate the player
      await _recreatePlayer();
    }
  }

  /// Dispose resources
  void dispose() {
    _audioPlayer?.dispose();
    _audioPlayer = null;
    _isInitialized = false;
  }
}




