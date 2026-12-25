import 'dart:ui' as ui;
import 'dart:math';

/// A simple SVG path parser that converts SVG `d` strings into [Path] objects.
/// Supports a subset of SVG commands: M, L, A, C, Q, Z.
class SvgPathParser {
  /// Parses an SVG path string into a [Path].
  ///
  /// [svgPath] is the `d` attribute string of an SVG `<path>`.
  /// [scaleX], [scaleY] are applied to x and y coordinates respectively.
  /// [offsetX], [offsetY] are applied to x and y coordinates after scaling.
  static ui.Path parse(
    String svgPath, {
    double scaleX = 1.0,
    double scaleY = 1.0,
    double offsetX = 0.0,
    double offsetY = 0.0,
    double jitter = 0.0,
  }) {
    final path = ui.Path();
    final random = Random();
    double jx() => jitter == 0 ? 0.0 : (random.nextDouble() - 0.5) * jitter;
    double jy() => jitter == 0 ? 0.0 : (random.nextDouble() - 0.5) * jitter;
    if (svgPath.isEmpty) return path;

    // Tokenization: add spaces around letters, handle negative signs without spaces
    final parsedString = svgPath
        .replaceAllMapped(RegExp(r'([A-Za-z])'), (m) => ' ${m.group(1)} ')
        .replaceAll(RegExp(r'(?<![A-Za-z\seE])(?=-)'), ' ') // Separate negatives, but not scientific e
        .replaceAll(',', ' ');

    final tokens = parsedString
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();

    int index = 0;
    String currentCommand = '';

    double currentX = 0.0;
    double currentY = 0.0;

    double pX(String token) => double.parse(token) * scaleX + offsetX;
    double pY(String token) => double.parse(token) * scaleY + offsetY;

    while (index < tokens.length) {
      final token = tokens[index];

      if (RegExp(r'[A-Za-z]').hasMatch(token)) {
        currentCommand = token;
        index++;
      }

      switch (currentCommand) {
        case 'M':
        case 'm':
          final isRelative = currentCommand == 'm';
          final x = pX(tokens[index++]);
          final y = pY(tokens[index++]);
          currentX = isRelative ? currentX + x : x;
          currentY = isRelative ? currentY + y : y;
          path.moveTo(currentX, currentY);

          // If a moveto is followed by multiple pairs of coordinates,
          // the subsequent pairs are treated as implicit lineto commands.
          currentCommand = isRelative ? 'l' : 'L';
          break;
        case 'L':
        case 'l':
          final isRelative = currentCommand == 'l';
          final x = pX(tokens[index++]);
          final y = pY(tokens[index++]);
          currentX = (isRelative ? currentX + x : x) + jx();
          currentY = (isRelative ? currentY + y : y) + jy();
          path.lineTo(currentX, currentY);
          break;
        case 'A':
        case 'a':
          final isRelative = currentCommand == 'a';
          final rx = double.parse(tokens[index++]) * scaleX;
          final ry = double.parse(tokens[index++]) * scaleY;
          final xAxisRotation = double.parse(tokens[index++]); // degrees
          final largeArcFlag = tokens[index++] == '1';
          final sweepFlag = tokens[index++] == '1';
          final endX = pX(tokens[index++]);
          final endY = pY(tokens[index++]);
          
          currentX = (isRelative ? currentX + endX : endX) + jx();
          currentY = (isRelative ? currentY + endY : endY) + jy();

          path.arcToPoint(
            ui.Offset(currentX, currentY),
            radius: ui.Radius.elliptical(rx, ry),
            rotation: xAxisRotation,
            largeArc: largeArcFlag,
            clockwise: sweepFlag,
          );
          break;
        case 'C':
        case 'c':
          final isRelative = currentCommand == 'c';
          final x1 = pX(tokens[index++]);
          final y1 = pY(tokens[index++]);
          final x2 = pX(tokens[index++]);
          final y2 = pY(tokens[index++]);
          final x = pX(tokens[index++]);
          final y = pY(tokens[index++]);

          final cX1 = (isRelative ? currentX + x1 : x1) + jx();
          final cY1 = (isRelative ? currentY + y1 : y1) + jy();
          final cX2 = (isRelative ? currentX + x2 : x2) + jx();
          final cY2 = (isRelative ? currentY + y2 : y2) + jy();
          currentX = (isRelative ? currentX + x : x) + jx();
          currentY = (isRelative ? currentY + y : y) + jy();

          path.cubicTo(cX1, cY1, cX2, cY2, currentX, currentY);
          break;
        case 'Q':
        case 'q':
          final isRelative = currentCommand == 'q';
          final x1 = pX(tokens[index++]);
          final y1 = pY(tokens[index++]);
          final x = pX(tokens[index++]);
          final y = pY(tokens[index++]);

          final cX1 = (isRelative ? currentX + x1 : x1) + jx();
          final cY1 = (isRelative ? currentY + y1 : y1) + jy();
          currentX = (isRelative ? currentX + x : x) + jx();
          currentY = (isRelative ? currentY + y : y) + jy();

          path.quadraticBezierTo(cX1, cY1, currentX, currentY);
          break;
        case 'Z':
        case 'z':
          path.close();
          break;
        default:
          index++; // Skip unsupported or parse errors
          break;
      }
    }

    return path;
  }
}
