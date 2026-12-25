import 'package:flutter/foundation.dart';

/// Bản web: chỉ ghi ra console trình duyệt.
class LoggerService {
  LoggerService._();
  static final LoggerService instance = LoggerService._();

  void logInfo(String message) => debugPrint('[INFO] $message');

  Future<void> logError(dynamic error, StackTrace? stack, {String? reason, bool fatal = false}) async {
    debugPrint('[ERROR] ${reason ?? ''} $error');
  }
}
