# WISBIN project architecture

## Localization

Flutter's official localization generator reads `lib/l10n/app_en.arb` and `app_ar.arb`. Widgets retrieve copy through `AppLocalizations`; Arabic uses natural administrator-dashboard terminology and Flutter supplies RTL direction automatically from the active locale. `LocaleController` updates the widget tree immediately and stores `en` or `ar` in SharedPreferences.

## Themes

`AppTheme` defines separate Material 3 color schemes. The dark scheme uses layered charcoal/teal surfaces instead of a black background, with explicit accessible primary, secondary, error, dialog, card, field, navigation, and status styling. `ThemeModeController` supports light, dark, and system mode, updating immediately and persisting the selection.

## Fixed routing domain

`lib/domain/waste.dart` is the sole source of truth:

| Bin | English | Arabic | Enum |
| --- | --- | --- | --- |
| 1 | Metal | معدن | `metal` |
| 2 | Plastic | بلاستيك | `plastic` |
| 3 | Paper | ورق | `paper` |
| 4 | Other | أخرى | `other` |

Glass must not be modeled or displayed independently. All deterministic repository events are constructed with a matching category and bin; the model asserts this invariant in debug builds and tests validate the complete data set.

## Settings

Settings exposes theme, language, notifications, fill-level alert threshold, low-confidence alert threshold, administrator profile, version, and logout. Theme and locale quick controls also remain available outside Settings on login and every main AppBar.
