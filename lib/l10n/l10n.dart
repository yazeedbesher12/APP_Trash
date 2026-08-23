import '../domain/waste.dart';
import 'app_localizations.dart';

extension WasteTypeLocalization on WasteType {
  String label(AppLocalizations l10n) => switch (this) {
    WasteType.metal => l10n.metal,
    WasteType.plastic => l10n.plastic,
    WasteType.paper => l10n.paper,
    WasteType.other => l10n.other,
  };
}

extension RelativeTimeLocalization on AppLocalizations {
  String relativeTimeFromMinutes(int totalMinutes) {
    final minutes = totalMinutes.clamp(0, 999999999);
    if (minutes < 60) return minutesAgo(minutes);
    if (minutes < 24 * 60) return hoursAgo(minutes ~/ 60);
    if (minutes < 30 * 24 * 60) return daysAgo(minutes ~/ (24 * 60));
    if (minutes < 365 * 24 * 60) {
      return monthsAgo(minutes ~/ (30 * 24 * 60));
    }
    return yearsAgo(minutes ~/ (365 * 24 * 60));
  }
}
