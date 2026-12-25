import 'package:mingo_games/l10n/l10n_extension.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:flutter/material.dart';

class ApiErrorWidget extends StatelessWidget {
  final String? message;
  final VoidCallback onRetry;
  final String? imagePath;

  const ApiErrorWidget({
    super.key,
    this.message,
    required this.onRetry,
    this.imagePath,
  });

  @override
  Widget build(BuildContext context) {
    final scaler = ScreenScaler(context);

    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: scaler.w(24)),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              imagePath ?? 'assets/images/empty-state.png',
              width: scaler.w(200),
              height: scaler.h(200),
            ),
            SizedBox(height: scaler.h(32)),
            Text(
              message ?? context.l10n.network_error_message,
              style: TextStyle(
                fontSize: scaler.f(18),
                fontWeight: FontWeight.w600,
                color: const Color(0xFF2E2E2E),
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: scaler.h(32)),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: onRetry,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFE8C8D),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(scaler.r(24)),
                  ),
                  padding: EdgeInsets.symmetric(vertical: scaler.h(14)),
                ),
                child: Text(
                  context.l10n.retry,
                  style: TextStyle(
                    fontSize: scaler.f(16),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
