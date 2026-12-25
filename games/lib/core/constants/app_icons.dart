// ignore_for_file: constant_identifier_names

import 'package:flutter/widgets.dart';

// Local replacement for the subset of `icons_plus` used by the app.
// `icons_plus` (unmaintained since 2023) extends IconData, which is a final
// class in newer Flutter versions and no longer compiles. Fonts are bundled
// from assets/fonts/icons/ (MingCute: Apache-2.0, Heroicons: MIT).

class MingCute {
  MingCute._();

  static const _family = 'MingCute';

  static const calendar_2_line = IconData(0xea95, fontFamily: _family);
  static const close_fill = IconData(0xeb36, fontFamily: _family);
  static const dashboard_4_line = IconData(0xebcd, fontFamily: _family);
  static const eye_line = IconData(0xec8d, fontFamily: _family);
  static const filter_line = IconData(0xece3, fontFamily: _family);
  static const left_line = IconData(0xeea1, fontFamily: _family);
  static const pencil_2_line = IconData(0xefed, fontFamily: _family);
  static const play_fill = IconData(0xf026, fontFamily: _family);
  static const user_4_line = IconData(0xf2bb, fontFamily: _family);
  static const volume_fill = IconData(0xf30e, fontFamily: _family);
  static const volume_line = IconData(0xf30f, fontFamily: _family);
}

class HeroIcons {
  HeroIcons._();

  static const play_circle = IconData(0xe9e2, fontFamily: 'HeroIcons');
}
