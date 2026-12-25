import 'package:flutter/widgets.dart';

class ScreenScaler {
  static const double baseWidth = 390.0; // iPhone 14 width
  static const double baseHeight = 844.0; // iPhone 14 height

  final BuildContext context;
  late double screenWidth;
  late double screenHeight;
  late double scaleWidth;
  late double scaleHeight;

  ScreenScaler(this.context) {
    final mediaQuery = MediaQuery.of(context);
    screenWidth = mediaQuery.size.width;
    screenHeight = mediaQuery.size.height;
    scaleWidth = screenWidth / baseWidth;
    scaleHeight = screenHeight / baseHeight;
  }

  // Scale dựa trên width
  double w(double value) => value * scaleWidth;

  // Scale dựa trên height
  double h(double value) => value * scaleHeight;

  // Scale font size (dựa trên width)
  double f(double value) => value * scaleWidth;

  // Scale spacing/padding
  double s(double value) => value * scaleWidth;

  // Scale radius
  double r(double value) => value * scaleWidth;

  // Helper cho symmetric padding
  EdgeInsets p(double horizontal, double vertical) {
    return EdgeInsets.symmetric(
      horizontal: s(horizontal),
      vertical: s(vertical),
    );
  }

  // Helper cho all padding
  EdgeInsets pa(double value) {
    return EdgeInsets.all(s(value));
  }
}
