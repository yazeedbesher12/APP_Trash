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
