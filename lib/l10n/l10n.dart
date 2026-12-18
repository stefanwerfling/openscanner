import 'package:flutter/widgets.dart';

import '../models/document.dart';
import '../services/ai_ocr_service.dart';
import 'app_localizations.dart';

export 'app_localizations.dart';

extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

extension PageFilterLabel on PageFilter {
  String label(AppLocalizations l10n) => switch (this) {
    PageFilter.original => l10n.filterOriginal,
    PageFilter.enhanced => l10n.filterEnhanced,
    PageFilter.grayscale => l10n.filterGrayscale,
    PageFilter.blackWhite => l10n.filterBlackWhite,
  };
}

/// Human-readable, localized message for [error].
String describeError(AppLocalizations l10n, Object error) {
  if (error is! AiOcrException) return '$error';
  final message = switch (error.kind) {
    AiOcrError.noConnection => l10n.aiNoConnection,
    AiOcrError.connection => l10n.aiConnectionError(error.detail ?? ''),
    AiOcrError.emptyResponse => l10n.aiEmptyResponse,
    AiOcrError.noText => l10n.aiNoText,
    AiOcrError.unauthorized => l10n.aiUnauthorized,
    AiOcrError.forbidden => l10n.aiForbidden,
    AiOcrError.notFound => l10n.aiNotFound,
    AiOcrError.rateLimited => l10n.aiRateLimited,
    AiOcrError.server => l10n.aiServerError(error.statusCode ?? 0),
    AiOcrError.request => l10n.aiRequestFailed(error.statusCode ?? 0),
  };
  // For connection errors the detail is already part of the message.
  final detail = error.kind == AiOcrError.connection ? null : error.detail;
  return detail == null ? message : '$message\n$detail';
}
