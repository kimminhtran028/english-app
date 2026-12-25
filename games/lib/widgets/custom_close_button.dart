import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mingo_games/utils/screen_scaler.dart';

class CustomCloseButton extends StatelessWidget {
  const CustomCloseButton({super.key, this.onPressed, this.color});

  final VoidCallback? onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final ScreenScaler scaler = ScreenScaler(context);

    return GestureDetector(
      onTap: onPressed ?? () => Navigator.of(context).pop(),
      child: Container(
        width: scaler.s(40),
        height: scaler.s(40),
        decoration: BoxDecoration(
          color: color ?? const Color(0xFFFFF4F4),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: SvgPicture.asset(
            'assets/images/mdi_close-outline.svg',
            width: scaler.f(24),
            height: scaler.f(24),
            colorFilter: const ColorFilter.mode(
              Color(0xFFFEB7B7),
              BlendMode.srcIn,
            ),
          ),
        ),
      ),
    );
  }
}
