import 'dart:async';

import 'package:flutter/services.dart';

class StreakCelebration {
  final double progress;
  final int milestonePercent;

  const StreakCelebration({
    required this.progress,
    required this.milestonePercent,
  });
}

class StreakService {
  StreakService._internal();

  static final StreakService _instance = StreakService._internal();

  factory StreakService() => _instance;

  final StreamController<StreakCelebration> _celebrationController =
      StreamController<StreakCelebration>.broadcast();

  final List<int> _defaultMilestones = [25, 50, 75, 100];

  List<int> _milestones = [25, 50, 75, 100];
  final Set<int> _triggeredMilestones = {};

  int _totalTargets = 0;
  int _currentStreak = 0;

  Stream<StreakCelebration> get celebrationStream =>
      _celebrationController.stream;

  int get currentStreak => _currentStreak;

  double get progress =>
      _totalTargets <= 0 ? 0 : _currentStreak / _totalTargets;

  void startSession({required int totalTargets, List<int>? milestones}) {
    _totalTargets = totalTargets;
    _currentStreak = 0;
    _milestones = List<int>.from(milestones ?? _defaultMilestones)..sort();
    _triggeredMilestones.clear();
  }

  void updateTotalTargets(int totalTargets) {
    if (totalTargets <= 0) return;
    _totalTargets = totalTargets;
  }

  void recordAnswer({required bool isCorrect}) {
    if (_totalTargets <= 0) {
      return;
    }

    if (!isCorrect) {
      _currentStreak = 0;
      return;
    }

    _currentStreak++;
    final progressPercent = (_currentStreak / _totalTargets) * 100;
    for (final milestone in _milestones) {
      if (!_triggeredMilestones.contains(milestone) &&
          progressPercent >= milestone) {
        _triggeredMilestones.add(milestone);
        _celebrationController.add(
          StreakCelebration(
            progress: (_currentStreak / _totalTargets).clamp(0, 1),
            milestonePercent: milestone,
          ),
        );
        HapticFeedback.heavyImpact();
        break;
      }
    }
  }

  void resetSession() {
    _currentStreak = 0;
    _triggeredMilestones.clear();
  }

  Future<void> dispose() async {
    await _celebrationController.close();
  }
}

