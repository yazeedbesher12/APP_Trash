import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const themePreferenceKey = 'wisbin.theme_mode';
const localePreferenceKey = 'wisbin.locale';
const notificationsPreferenceKey = 'wisbin.notifications';
const fillThresholdPreferenceKey = 'wisbin.fill_threshold';
const confidenceThresholdPreferenceKey = 'wisbin.confidence_threshold';

final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) =>
      throw StateError('SharedPreferences must be initialized at startup.'),
);

final themeModeProvider = StateNotifierProvider<ThemeModeController, ThemeMode>(
  (ref) {
    return ThemeModeController(ref.watch(sharedPreferencesProvider));
  },
);

class ThemeModeController extends StateNotifier<ThemeMode> {
  ThemeModeController(this._preferences)
    : super(_read(_preferences.getString(themePreferenceKey)));

  final SharedPreferences _preferences;

  static ThemeMode _read(String? value) => switch (value) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    await _preferences.setString(themePreferenceKey, mode.name);
  }

  Future<void> toggle(Brightness platformBrightness) {
    final isDark =
        state == ThemeMode.dark ||
        (state == ThemeMode.system && platformBrightness == Brightness.dark);
    return setMode(isDark ? ThemeMode.light : ThemeMode.dark);
  }
}

final localeProvider = StateNotifierProvider<LocaleController, Locale>((ref) {
  return LocaleController(ref.watch(sharedPreferencesProvider));
});

class LocaleController extends StateNotifier<Locale> {
  LocaleController(this._preferences)
    : super(Locale(_preferences.getString(localePreferenceKey) ?? 'en'));

  final SharedPreferences _preferences;

  Future<void> setLocale(Locale locale) async {
    if (locale.languageCode != 'en' && locale.languageCode != 'ar') return;
    state = Locale(locale.languageCode);
    await _preferences.setString(localePreferenceKey, locale.languageCode);
  }

  Future<void> toggle() =>
      setLocale(Locale(state.languageCode == 'ar' ? 'en' : 'ar'));
}

final notificationProvider = StateNotifierProvider<BoolPreference, bool>((ref) {
  return BoolPreference(
    ref.watch(sharedPreferencesProvider),
    notificationsPreferenceKey,
    true,
  );
});

class BoolPreference extends StateNotifier<bool> {
  BoolPreference(this._preferences, this._key, bool fallback)
    : super(_preferences.getBool(_key) ?? fallback);
  final SharedPreferences _preferences;
  final String _key;

  Future<void> setValue(bool value) async {
    state = value;
    await _preferences.setBool(_key, value);
  }
}

final fillThresholdProvider = StateNotifierProvider<DoublePreference, double>((
  ref,
) {
  return DoublePreference(
    ref.watch(sharedPreferencesProvider),
    fillThresholdPreferenceKey,
    80,
  );
});

final confidenceThresholdProvider =
    StateNotifierProvider<DoublePreference, double>((ref) {
      return DoublePreference(
        ref.watch(sharedPreferencesProvider),
        confidenceThresholdPreferenceKey,
        70,
      );
    });

class DoublePreference extends StateNotifier<double> {
  DoublePreference(this._preferences, this._key, double fallback)
    : super(_preferences.getDouble(_key) ?? fallback);
  final SharedPreferences _preferences;
  final String _key;

  Future<void> setValue(double value) async {
    state = value;
    await _preferences.setDouble(_key, value);
  }
}
