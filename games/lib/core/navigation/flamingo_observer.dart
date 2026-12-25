import 'package:mingo_games/core/audio/background_music_service.dart';
import 'package:mingo_games/widgets/mixins/flamingo_mix_mode_mixin.dart';
import 'package:flutter/material.dart';

class FlamingoNavigationObserver extends NavigatorObserver {
  /// Name of the top-most PAGE route on the root navigator. Popup routes
  /// (dialogs, bottom sheets) are ignored so they don't clobber the value.
  static final ValueNotifier<String?> currentRoute = ValueNotifier<String?>(
    null,
  );

  static String? get currentRouteName => currentRoute.value;

  final BackgroundMusicService _musicService = BackgroundMusicService();

  final Set<String> _gameRoutes = {
    '/get-started-game',
    '/mix-mode-game',
    '/say-the-word',
    '/game-p2',
    '/say-the-sentence',
    '/complete-the-sentence',
    '/answer-the-question',
    '/words-game',
    '/spot-the-difference',
    '/match-the-picture',
    '/match-the-shadow',
    '/translate-game',
    '/listen-and-build-sentence',
    '/find-my-name',
    '/lets-count',
    '/shadow-memory',
    '/listen_and_repeat',
    '/look-listen-write',
    '/listen-and-tick-or-cross',
    '/listen-and-tick-the-correct-picture',
    '/listen-the-sentence-and-tick-the-correct-picture',
    '/read-and-match',
    '/read-and-tick-or-cross',
    '/look-and-say',
    '/look-listen-and-trace',
    '/spin-the-wheel',
    '/find-and-circle',
    '/listen-and-circle',
    '/point-and-say',
    '/write-to-fill-the-blank',
    '/write-and-spell-the-letter',
    // Màn tráo thẻ: nhạc nền tắt suốt lượt chơi, kể cả ở màn chuyển tiếp
    // giữa hai chủ đề, và chỉ bật lại khi pop về lưới chọn chủ đề.
    '/flashcard-player',
  };
  final Set<String> _noMusicRoutes = {'/auth'};

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute) {
      currentRoute.value = route.settings.name;
    }
    _clearCacheIfNeeded(route);
    _handleMusicOnPush(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute is PageRoute) {
      currentRoute.value = previousRoute.settings.name;
    }
    // Clear cache if we are popping A GAME route
    final poppedRouteName = route.settings.name;
    if (poppedRouteName != null && _gameRoutes.contains(poppedRouteName)) {
      FlamingoMixModeMixin.clearFlamingoCache();
    }

    if (previousRoute != null) {
      _clearCacheIfNeeded(previousRoute);
      _handleMusicOnPop(previousRoute);
    }
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (newRoute is PageRoute) {
      currentRoute.value = newRoute.settings.name;
    }
    if (newRoute != null) {
      _clearCacheIfNeeded(newRoute);
      _handleMusicOnPush(newRoute);
    }
  }

  void _handleMusicOnPush(Route<dynamic> route) {
    final routeName = route.settings.name;
    if (routeName != null && _gameRoutes.contains(routeName)) {
      _musicService.pauseForGame();
    } else if (routeName != null && _noMusicRoutes.contains(routeName)) {
      _musicService.pause();
    }
  }

  void _handleMusicOnPop(Route<dynamic> newTopRoute) {
    final routeName = newTopRoute.settings.name;
    if (routeName == null || !_gameRoutes.contains(routeName)) {
      if (routeName != null && !_noMusicRoutes.contains(routeName)) {
        _musicService.resumeFromGame();
      }
    }
  }

  void _clearCacheIfNeeded(Route<dynamic> route) {
    final String? routeName = route.settings.name;
    if (routeName == '/home' || routeName == null && _isHomeRoute(route)) {
      FlamingoMixModeMixin.clearFlamingoCache();
    }
  }

  bool _isHomeRoute(Route<dynamic> route) {
    return route.settings.name?.contains('home') ?? false;
  }
}
