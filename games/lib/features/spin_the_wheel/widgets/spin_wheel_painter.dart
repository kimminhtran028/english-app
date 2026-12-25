import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:mingo_games/features/spin_the_wheel/model/spin_wheel_item.dart';

/// Paints the fortune wheel: a white rim, one equal segment per item, a
/// numbered badge per segment and — while landing — the winning segment
/// expanding from its slice until it covers the whole wheel.
///
/// [rotation] is applied inside the painter (instead of Transform.rotate on
/// the widget) so the badge numbers can stay upright while the wheel spins.
class SpinWheelPainter extends CustomPainter {
  SpinWheelPainter({
    required this.items,
    required this.rotation,
    this.winnerIndex,
    this.winnerProgress = 0,
    this.winnerBadgeProgress = 0,
  });

  final List<SpinWheelItem> items;
  final double rotation;
  final int? winnerIndex;

  /// 0 → winner slice untouched, 1 → winner color covers the whole wheel.
  final double winnerProgress;

  /// 0 → winner badge on its slice, 1 → badge enlarged at the wheel center
  /// (where the hidden SPIN button was).
  final double winnerBadgeProgress;

  /// 12 o'clock, where the flamingo and the arrow point at the result.
  static const double _topAngle = -math.pi / 2;

  @override
  void paint(Canvas canvas, Size size) {
    if (items.isEmpty) return;

    final center = size.center(Offset.zero);
    final outerRadius = size.shortestSide / 2;
    final gradientRimWidth = outerRadius * 0.045;
    final whiteRimWidth = outerRadius * 0.06;
    final wheelRadius = outerRadius - gradientRimWidth - whiteRimWidth;
    final sweep = 2 * math.pi / items.length;
    final rect = Rect.fromCircle(center: center, radius: wheelRadius);

    canvas.drawCircle(
      center + Offset(0, outerRadius * 0.03),
      outerRadius,
      Paint()
        ..color = const Color(0x552EABFB)
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 14),
    );
    canvas.drawCircle(
      center,
      outerRadius,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFF8ABF), Color(0xFF91D3FD)],
        ).createShader(Rect.fromCircle(center: center, radius: outerRadius)),
    );
    // White band between the gradient rim and the segments.
    canvas.drawCircle(
      center,
      outerRadius - gradientRimWidth,
      Paint()..color = Colors.white,
    );

    for (var i = 0; i < items.length; i++) {
      final start = _topAngle + rotation + i * sweep;
      canvas.drawArc(rect, start, sweep, true, Paint()..color = items[i].color);
    }

    if (items.length > 1) {
      final linePaint =
          Paint()
            ..color = Colors.white
            ..strokeWidth = wheelRadius * 0.015
            ..strokeCap = StrokeCap.round;
      for (var i = 0; i < items.length; i++) {
        final a = _topAngle + rotation + i * sweep;
        canvas.drawLine(
          center,
          center + Offset(math.cos(a), math.sin(a)) * wheelRadius,
          linePaint,
        );
      }
    }

    // With a single item there is no spin: its label lives in the center
    // play button instead, so skip the on-wheel badge to avoid a duplicate.
    if (items.length > 1) {
      for (var i = 0; i < items.length; i++) {
        // Winner badge is drawn separately once it starts moving to center.
        if (i == winnerIndex && winnerBadgeProgress > 0) continue;
        final mid = _topAngle + rotation + (i + 0.5) * sweep;
        _drawBadge(canvas, center, wheelRadius, mid, items[i]);
      }
    }

    final winner = winnerIndex;
    if (winner != null && winner < items.length) {
      if (winnerProgress > 0) {
        // The winner has landed with its center at the top, so the overlay
        // can grow symmetrically around 12 o'clock and stay aligned with the
        // slice.
        final expandedSweep =
            ui.lerpDouble(sweep, 2 * math.pi, winnerProgress)!;
        canvas.drawArc(
          rect,
          _topAngle - expandedSweep / 2,
          expandedSweep,
          true,
          Paint()..color = items[winner].color,
        );
      }
      if (winnerBadgeProgress > 0) {
        // Badge travels from its landed slice position into the center,
        // growing on the way, and stays on top of the color flood.
        final startPos =
            center +
            Offset(math.cos(_topAngle), math.sin(_topAngle)) *
                (wheelRadius * 0.63);
        final pos = Offset.lerp(startPos, center, winnerBadgeProgress)!;
        final radius =
            ui.lerpDouble(
              wheelRadius * 0.145,
              wheelRadius * 0.24,
              winnerBadgeProgress,
            )!;
        _drawBadgeAt(canvas, pos, radius, items[winner]);
      }
    }
  }

  void _drawBadge(
    Canvas canvas,
    Offset center,
    double wheelRadius,
    double angle,
    SpinWheelItem item,
  ) {
    final pos =
        center + Offset(math.cos(angle), math.sin(angle)) * (wheelRadius * 0.63);
    _drawBadgeAt(canvas, pos, wheelRadius * 0.145, item);
  }

  void _drawBadgeAt(
    Canvas canvas,
    Offset pos,
    double badgeRadius,
    SpinWheelItem item,
  ) {
    // Translucent white ring around the badge, letting the segment color
    // show through (same frosted style as the SPIN button rim).
    final ringWidth = badgeRadius * 0.3;
    canvas.drawCircle(
      pos,
      badgeRadius + ringWidth / 2,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = ringWidth,
    );
    canvas.drawCircle(pos, badgeRadius, Paint()..color = Colors.white);

    final textPainter = TextPainter(
      text: TextSpan(
        text: '${item.label}',
        style: TextStyle(
          color: item.color,
          fontSize: badgeRadius * 1.15,
          fontWeight: FontWeight.w800,
          fontFamily: 'Outfit',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(
      canvas,
      pos - Offset(textPainter.width / 2, textPainter.height / 2),
    );
  }

  @override
  bool shouldRepaint(SpinWheelPainter oldDelegate) =>
      oldDelegate.items != items ||
      oldDelegate.rotation != rotation ||
      oldDelegate.winnerIndex != winnerIndex ||
      oldDelegate.winnerProgress != winnerProgress ||
      oldDelegate.winnerBadgeProgress != winnerBadgeProgress;
}
