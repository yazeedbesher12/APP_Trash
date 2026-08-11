# WISBIN implementation rules

## Product invariants

- The application supports English (`en`, LTR) and Arabic (`ar`, RTL) through Flutter ARB localization. All user-facing copy belongs in `lib/l10n/app_*.arb`; do not hardcode copy in widgets.
- Light, dark, and system theme choices are controlled through Riverpod and persisted with SharedPreferences. Both palettes must retain readable Material 3 contrast.
- WISBIN has exactly four waste categories in this permanent order: Bin 1 Metal, Bin 2 Plastic, Bin 3 Paper, Bin 4 Other.
- `WasteType` and its extension in `lib/domain/waste.dart` are the only source of category-to-bin truth. Never reproduce that mapping in a screen or repository.
- Do not introduce Glass as a standalone category. Glass belongs to Other when represented by upstream data.
- Deterministic sample events must always use the canonical bin assigned to their waste type.

## Verification

Run `flutter gen-l10n`, `dart format .`, `flutter analyze`, and `flutter test` after changing localized UI, preferences, models, or sample data.
