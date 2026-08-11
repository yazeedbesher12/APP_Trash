# WISBIN

WISBIN is a bilingual Flutter administrator dashboard for a four-bin smart waste sorting station.

## Product decisions

- English and Arabic are fully localized with ARB files. Locale changes are immediate, Arabic uses RTL, English uses LTR, and the choice persists locally.
- Professional light and environmental dark Material 3 palettes are available. Light, dark, and system choices are managed with Riverpod and persisted locally.
- Theme and `AR / EN` controls are available on login, in the application header, and in Settings.
- The fixed routing rule is: Metal → Bin 1, Plastic → Bin 2, Paper → Bin 3, Other → Bin 4. `WasteType` contains exactly those values; Glass is not a standalone category.

## Run

```sh
flutter pub get
flutter gen-l10n
flutter run
```

The sign-in fields contain local demonstration credentials. Authentication is a presentation-layer demo and does not contact a server.

## Verify

```sh
flutter analyze
flutter test
```

Tests cover theme and language switching, persistence, RTL/LTR direction, Arabic layout overflow, the complete locale/theme dashboard matrix, canonical bin mapping, and deterministic event validity.
