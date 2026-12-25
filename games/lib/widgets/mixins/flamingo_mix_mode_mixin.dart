import 'package:flutter/material.dart';

mixin FlamingoMixModeMixin<T extends StatefulWidget> on State<T> {
  static final Set<String> _shownFlamingoKeys = <String>{};

  bool _showFlamingo = false;
  bool _flamingoAnimationComplete = false;
  bool _hasShownFlamingo = false;
  bool _isDataLoaded = false;

  bool get showFlamingo => _showFlamingo;
  bool get flamingoAnimationComplete => _flamingoAnimationComplete;
  bool get hasShownFlamingo =>
      _hasShownFlamingo || _shownFlamingoKeys.contains(_flamingoKey);

  bool get isVisible;
  bool get isMixMode;

  String get _flamingoKey => T.toString();

  static void clearFlamingoCache() {
    _shownFlamingoKeys.clear();
  }

  void markDataLoaded() {
    _isDataLoaded = true;
  }

  void showFlamingoAnimation() {
    // Add a guard to prevent triggering the animation again if it's already showing.
    // The `!_showFlamingo` condition already serves this purpose.
    if (mounted && !hasShownFlamingo && !_showFlamingo) {
      setState(() {
        _showFlamingo = true;
        _flamingoAnimationComplete = false;
        _hasShownFlamingo = true;
        _shownFlamingoKeys.add(_flamingoKey);
      });
    }
  }

  void handleFlamingoAnimationComplete() {
    if (mounted) {
      setState(() {
        _showFlamingo = false;
        _flamingoAnimationComplete = true;
      });
    }
  }

  void checkAndShowFlamingoOnLoad({required bool shouldShow}) {
    markDataLoaded();
    if (shouldShow && isVisible && !hasShownFlamingo) {
      showFlamingoAnimation();
    }
  }

  void handleVisibilityChange(bool oldVisible, bool newVisible) {
    if (!oldVisible && newVisible && _isDataLoaded && !hasShownFlamingo) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          showFlamingoAnimation();
        }
      });
    }
  }

  void resetFlamingoState() {
    _showFlamingo = false;
    _flamingoAnimationComplete = false;
    _hasShownFlamingo = false;
    _isDataLoaded = false;
  }
}
