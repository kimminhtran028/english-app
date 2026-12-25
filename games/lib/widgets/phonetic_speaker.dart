import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mingo_games/core/constants/app_icons.dart';

class PhoneticSpeaker extends StatefulWidget {
  final String phonetic;
  final VoidCallback onTap;
  final bool enabled;

  const PhoneticSpeaker({
    super.key,
    required this.phonetic,
    required this.onTap,
    this.enabled = true,
  });

  @override
  State<PhoneticSpeaker> createState() => _PhoneticSpeakerState();
}

class _PhoneticSpeakerState extends State<PhoneticSpeaker> {
  bool _isPressed = false;

  void _handleTapDown(TapDownDetails _) {
    setState(() {
      _isPressed = true;
    });
  }

  void _handleTapEnd([TapUpDetails? _]) {
    if (!_isPressed) return;
    setState(() {
      _isPressed = false;
    });
  }

  void _handleTapCancel() {
    if (!_isPressed) return;
    setState(() {
      _isPressed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final String display = _formatPhonetic(widget.phonetic);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          display,
          style: TextStyle(
            fontFamily: 'Montserrat',
            fontWeight: FontWeight.w500,
            fontSize: 28,
            // letterSpacing: 1.5,
            color:
                widget.enabled
                    ? const Color(0xFF6B7280)
                    : const Color(0xFF9CA3AF),
          ),
        ),
        const SizedBox(width: 8),
        IgnorePointer(
          ignoring: !widget.enabled,
          child: Opacity(
            opacity: widget.enabled ? 1.0 : 0.5,
            child: GestureDetector(
              onTap:
                  widget.enabled
                      ? () {
                        HapticFeedback.lightImpact();
                        widget.onTap();
                      }
                      : null,
              onTapDown: widget.enabled ? _handleTapDown : null,
              onTapUp: widget.enabled ? _handleTapEnd : null,
              onTapCancel: widget.enabled ? _handleTapCancel : null,
              child: AnimatedScale(
                scale: _isPressed ? 0.92 : 1,
                duration: const Duration(milliseconds: 120),
                curve: Curves.easeOut,
                child: Container(
                  width: 45,
                  height: 45,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(50),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                    border: Border.all(
                      color:
                          widget.enabled
                              ? const Color(0xFFE5E7EB)
                              : const Color(0xFFD1D5DB),
                    ),
                  ),
                  child: Center(
                    child: Icon(
                      MingCute.volume_line,
                      size: 20,
                      color:
                          widget.enabled
                              ? const Color(0xFF1F2937)
                              : const Color(0xFF9CA3AF),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _formatPhonetic(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return '';
    final starts = trimmed.startsWith('/');
    final ends = trimmed.endsWith('/');
    if (starts && ends) return trimmed;
    if (starts && !ends) return '$trimmed/';
    if (!starts && ends) return '/$trimmed';
    return '/$trimmed/';
  }
}
