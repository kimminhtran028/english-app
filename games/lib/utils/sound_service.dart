import 'dart:async';
import 'package:audioplayers/audioplayers.dart';

class SoundService {
  SoundService._();

  static final AudioPlayer _player =
      AudioPlayer()..setReleaseMode(ReleaseMode.stop);

  static final AudioPlayer _promptPlayer =
      AudioPlayer()..setReleaseMode(ReleaseMode.stop);

  // Separate player for short UI sounds (click, etc.) so they don't interrupt main audio
  static final AudioPlayer _uiPlayer =
      AudioPlayer()..setReleaseMode(ReleaseMode.stop);

  // Separate looping player for sustained effects (e.g. the spinning wheel)
  // that must keep playing until explicitly stopped.
  static final AudioPlayer _loopPlayer =
      AudioPlayer()..setReleaseMode(ReleaseMode.loop);

  static Completer<void>? _playerCompleter;
  static Completer<void>? _promptPlayerCompleter;
  static Completer<void>? _uiPlayerCompleter;

  static Future<void> _waitForComplete({Duration? timeout}) async {
    final completer = Completer<void>();
    _playerCompleter = completer;

    late final StreamSubscription<void> sub;
    sub = _player.onPlayerComplete.listen((_) {
      sub.cancel();
      if (!completer.isCompleted) completer.complete();
    });

    try {
      if (timeout != null) {
        await completer.future.timeout(timeout);
      } else {
        await completer.future.timeout(const Duration(seconds: 15));
      }
    } catch (_) {
    } finally {
      sub.cancel();
      if (_playerCompleter == completer) {
        _playerCompleter = null;
      }
    }
  }

  static Future<void> _waitForUiComplete({Duration? timeout}) async {
    final completer = Completer<void>();
    _uiPlayerCompleter = completer;

    late final StreamSubscription<void> sub;
    sub = _uiPlayer.onPlayerComplete.listen((_) {
      sub.cancel();
      if (!completer.isCompleted) completer.complete();
    });

    try {
      if (timeout != null) {
        await completer.future.timeout(timeout);
      } else {
        await completer.future.timeout(const Duration(seconds: 15));
      }
    } catch (_) {
    } finally {
      sub.cancel();
      if (_uiPlayerCompleter == completer) {
        _uiPlayerCompleter = null;
      }
    }
  }

  static Future<void> _waitForPromptComplete({Duration? timeout}) async {
    final completer = Completer<void>();
    _promptPlayerCompleter = completer;

    late final StreamSubscription<void> sub;
    sub = _promptPlayer.onPlayerComplete.listen((_) {
      sub.cancel();
      if (!completer.isCompleted) completer.complete();
    });

    try {
      if (timeout != null) {
        await completer.future.timeout(timeout);
      } else {
        await completer.future.timeout(const Duration(seconds: 15));
      }
    } catch (_) {
    } finally {
      sub.cancel();
      if (_promptPlayerCompleter == completer) {
        _promptPlayerCompleter = null;
      }
    }
  }

  static AssetSource _toAssetSource(String path) {
    final cleaned =
        path.startsWith('assets/') ? path.substring('assets/'.length) : path;
    return AssetSource(cleaned);
  }

  /// Đặt tốc độ phát cho player chính.
  ///
  /// Gọi sau khi đã play: đặt trước lúc chưa có source thì một số nền tảng bỏ
  /// qua. Tốc độ dính lại trên player nên lần phát nào cũng phải đặt lại, kể cả
  /// khi muốn về 1.0 — nếu không, tiếng sau thừa hưởng tốc độ của tiếng trước.
  static Future<void> _applyRate(double rate) async {
    try {
      await _player.setPlaybackRate(rate);
    } catch (_) {}
  }

  static Future<void> play(String assetPath, {double rate = 1.0}) async {
    try {
      await _player.play(_toAssetSource(assetPath));
      await _applyRate(rate);
    } catch (_) {}
  }

  /// Play a short UI sound (e.g. click) on a separate player so it doesn't interrupt main audio.
  static Future<void> playUi(String assetPath) async {
    try {
      await _uiPlayer.play(_toAssetSource(assetPath));
    } catch (_) {}
  }

  /// Play a UI sound on the UI player and wait for it to finish.
  static Future<void> playUiAndWait(
    String assetPath, {
    Duration? timeout,
  }) async {
    try {
      final completeFuture = _waitForUiComplete(timeout: timeout);
      await _uiPlayer.play(_toAssetSource(assetPath));
      await completeFuture;
    } catch (_) {}
  }

  /// Play a sound that repeats until [stopLoop] is called.
  static Future<void> playLoop(String assetPath) async {
    try {
      await _loopPlayer.play(_toAssetSource(assetPath));
    } catch (_) {}
  }

  static Future<void> stopLoop() async {
    try {
      await _loopPlayer.stop();
    } catch (_) {}
  }

  static Future<void> playAndWait(
    String assetPath, {
    Duration? timeout,
    double rate = 1.0,
  }) async {
    try {
      final completeFuture = _waitForComplete(timeout: timeout);
      await _player.play(_toAssetSource(assetPath));
      await _applyRate(rate);
      await completeFuture;
    } catch (_) {}
  }

  /// Phát audio từ URL (ví dụ content['audio'] từ API).
  static Future<void> playUrl(String url, {double rate = 1.0}) async {
    if (url.isEmpty) return;
    try {
      await _player.play(UrlSource(url));
      await _applyRate(rate);
    } catch (_) {}
  }

  /// Phát audio từ URL và chờ phát xong (có timeout).
  static Future<void> playUrlAndWait(
    String url, {
    Duration? timeout,
    double rate = 1.0,
  }) async {
    if (url.isEmpty) return;
    try {
      final completeFuture = _waitForComplete(timeout: timeout);
      await _player.play(UrlSource(url));
      await _applyRate(rate);
      await completeFuture;
    } catch (_) {}
  }

  static Future<void> playPromptUrlAndWait(
    String url, {
    Duration? timeout,
  }) async {
    if (url.isEmpty) return;
    try {
      final completeFuture = _waitForPromptComplete(timeout: timeout);
      await _promptPlayer.play(UrlSource(url));
      await completeFuture;
    } catch (_) {}
  }

  static Future<void> stopPrompt() async {
    try {
      await _promptPlayer.stop();
      if (_promptPlayerCompleter != null &&
          !_promptPlayerCompleter!.isCompleted) {
        _promptPlayerCompleter!.complete();
      }
    } catch (_) {}
  }

  static Future<void> stop() async {
    try {
      await _player.stop();
      if (_playerCompleter != null && !_playerCompleter!.isCompleted) {
        _playerCompleter!.complete();
      }
    } catch (_) {}
  }

  static Future<void> stopAll() async {
    await Future.wait([stop(), stopPrompt(), _stopUi(), stopLoop()]);
  }

  static Future<void> _stopUi() async {
    try {
      await _uiPlayer.stop();
      if (_uiPlayerCompleter != null && !_uiPlayerCompleter!.isCompleted) {
        _uiPlayerCompleter!.complete();
      }
    } catch (_) {}
  }
}
