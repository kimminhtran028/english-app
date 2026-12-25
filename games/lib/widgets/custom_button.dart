import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/svg.dart';

class CustomButton extends StatefulWidget {
  final VoidCallback? onPressed;
  final String imagePath;
  final String label;

  const CustomButton({
    super.key,
    required this.onPressed,
    required this.imagePath,
    required this.label,
  });

  @override
  State<CustomButton> createState() => _CustomButtonState();
}

class _CustomButtonState extends State<CustomButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _iconTranslateX;
  late Animation<double> _iconOpacity;
  late Animation<double> _wavesTranslateX;
  late Animation<double> _wavesOpacity;
  bool _isPressed = false;
  bool _animationCompleted = false;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    _animationController.addStatusListener((status) {
      if (status == AnimationStatus.completed && _isPressed && mounted) {
        setState(() {
          _animationCompleted = true;
        });
        widget.onPressed?.call();
        Future.delayed(const Duration(milliseconds: 100), () {
          if (mounted) {
            setState(() {
              _isPressed = false;
            });
            _animationController.reset();
          }
        });
      }
    });

    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.97).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.0, 0.2, curve: Curves.easeInOut),
      ),
    );

    _iconTranslateX = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.1, 0.6, curve: Curves.easeInOut),
      ),
    );

    _iconOpacity = TweenSequence<double>([
      TweenSequenceItem(tween: Tween<double>(begin: 1.0, end: 1.0), weight: 10),
      TweenSequenceItem(tween: Tween<double>(begin: 1.0, end: 0.0), weight: 50),
    ]).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.1, 0.7, curve: Curves.easeIn),
      ),
    );

    _wavesTranslateX = Tween<double>(begin: -1.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.2, 0.8, curve: Curves.easeInOut),
      ),
    );

    _wavesOpacity = TweenSequence<double>([
      TweenSequenceItem(tween: Tween<double>(begin: 0.0, end: 1.0), weight: 30),
      TweenSequenceItem(tween: Tween<double>(begin: 1.0, end: 1.0), weight: 20),
      TweenSequenceItem(tween: Tween<double>(begin: 1.0, end: 0.0), weight: 50),
    ]).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.2, 0.8, curve: Curves.easeInOut),
      ),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails details) {
    _startAnimation();
  }

  void _onTap() {
    _startAnimation();
  }

  void _startAnimation() {
    if (!_isPressed && _animationController.status != AnimationStatus.forward) {
      setState(() {
        _isPressed = true;
      });
      _animationController.forward();
      HapticFeedback.lightImpact();
    }
  }

  double _getTextWidth(String text, double fontSize) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    return textPainter.width;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animationController,
      builder: (context, child) {
        final buttonColor =
            _animationCompleted
                ? const Color(0xFFDBFAFE)
                : Color.lerp(
                  const Color(0xFFAEF777),
                  const Color(0xFFDBFAFE),
                  _animationController.value,
                )!;

        final textColor =
            _animationCompleted
                ? const Color(0xFFFE8C8D)
                : Color.lerp(
                  const Color(0xFF1C274C),
                  const Color(0xFFFE8C8D),
                  _animationController.value,
                )!;

        final borderColor =
            _animationCompleted
                ? const Color(0xFFDBFAFE)
                : Color.lerp(
                  const Color(0xFFE7FFD2),
                  const Color(0xFFDBFAFE),
                  _animationController.value,
                )!;

        return Transform.scale(
          scale: _scaleAnimation.value,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(32),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(_isPressed ? 0.08 : 0.16),
                  offset: Offset(0, _isPressed ? 2 : 4),
                  blurRadius: _isPressed ? 6 : 13,
                  spreadRadius: 0,
                ),
              ],
            ),
            child: GestureDetector(
              onTap: _onTap,
              onTapDown: _onTapDown,
              child: Container(
                height: 60,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: borderColor,
                  borderRadius: BorderRadius.circular(36),
                ),
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),

                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: buttonColor,
                    borderRadius: BorderRadius.circular(32),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.white.withOpacity(0.8),
                        offset: const Offset(2, 1),
                        blurRadius: 5.8,
                        spreadRadius: -2,
                      ),
                      BoxShadow(
                        color: Colors.black.withOpacity(0.25),
                        offset: const Offset(-1, -2),
                        blurRadius: 4,
                        spreadRadius: -2,
                      ),
                    ],
                  ),

                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final buttonWidth = constraints.maxWidth;
                      final textWidth = _getTextWidth(widget.label, 18);
                      final iconStartPos = -textWidth / 2 - 12 - 15;
                      final iconEndPos = buttonWidth / 2 - 16 - 15;
                      final iconTranslateDistance = iconEndPos - iconStartPos;

                      return ClipRRect(
                        borderRadius: BorderRadius.circular(32),
                        child: Stack(
                          clipBehavior: Clip.hardEdge,
                          alignment: Alignment.center,
                          children: [
                            Text(
                              widget.label,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: textColor,
                              ),
                            ),
                            if (!_animationCompleted)
                              Transform.translate(
                                offset: Offset(
                                  -textWidth / 2 -
                                      12 -
                                      15 +
                                      _iconTranslateX.value *
                                          iconTranslateDistance,
                                  0,
                                ),
                                child: Opacity(
                                  opacity: _iconOpacity.value,
                                  child: SvgPicture.asset(
                                    widget.imagePath,
                                    width: 30,
                                    height: 30,
                                  ),
                                ),
                              ),
                            Transform.translate(
                              offset: Offset(
                                _wavesTranslateX.value * buttonWidth,
                                0,
                              ),
                              child: Opacity(
                                opacity: _wavesOpacity.value,
                                child: SvgPicture.asset(
                                  'assets/images/button-waves.svg',
                                  width: 200,
                                  height: 30,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
