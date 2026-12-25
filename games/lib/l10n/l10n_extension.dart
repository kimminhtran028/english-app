import 'package:flutter/material.dart';
import 'app_localizations.dart';

/// Extension để dễ dàng truy cập AppLocalizations
extension BuildContextExtension on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this)!;
}
