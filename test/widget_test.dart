import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wisbin/app.dart';
import 'package:wisbin/config/app_config.dart';
import 'package:wisbin/l10n/app_localizations.dart';
import 'package:wisbin/screens/main_shell.dart';
import 'package:wisbin/state/preferences.dart';
import 'package:wisbin/theme/app_theme.dart';

Future<SharedPreferences> mockPreferences([
  Map<String, Object> values = const {},
]) async {
  SharedPreferences.setMockInitialValues(values);
  return SharedPreferences.getInstance();
}

Widget testApp(SharedPreferences preferences) => ProviderScope(
  overrides: [
    sharedPreferencesProvider.overrideWithValue(preferences),
    appConfigProvider.overrideWithValue(
      const AppConfig(
        repositoryMode: RepositoryMode.mock,
        mockAutoLogin: false,
      ),
    ),
  ],
  child: const WisbinApp(),
);

Future<void> signInToMockApp(WidgetTester tester) async {
  await tester.pumpAndSettle();
  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), 'admin@wisbin.local');
  await tester.enterText(fields.at(1), 'local-test-password');
  await tester.tap(find.byKey(const Key('login-button')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('switches immediately between light and dark themes', (
    tester,
  ) async {
    final preferences = await mockPreferences({themePreferenceKey: 'light'});
    await tester.pumpWidget(testApp(preferences));

    expect(
      Theme.of(tester.element(find.byType(Scaffold).first)).brightness,
      Brightness.light,
    );
    await tester.tap(find.byKey(const Key('theme-toggle')));
    await tester.pumpAndSettle();

    expect(
      Theme.of(tester.element(find.byType(Scaffold).first)).brightness,
      Brightness.dark,
    );
  });

  test('persists selected theme and restores it', () async {
    final preferences = await mockPreferences();
    final controller = ThemeModeController(preferences);
    await controller.setMode(ThemeMode.dark);

    expect(preferences.getString(themePreferenceKey), 'dark');
    expect(ThemeModeController(preferences).state, ThemeMode.dark);
  });

  test('persists selected locale and restores it', () async {
    final preferences = await mockPreferences();
    final controller = LocaleController(preferences);
    await controller.setLocale(const Locale('ar'));

    expect(preferences.getString(localePreferenceKey), 'ar');
    expect(LocaleController(preferences).state, const Locale('ar'));
  });

  testWidgets('switches English LTR to Arabic RTL without restart', (
    tester,
  ) async {
    final preferences = await mockPreferences({localePreferenceKey: 'en'});
    await tester.pumpWidget(testApp(preferences));

    expect(
      Directionality.of(tester.element(find.text('Welcome back'))),
      TextDirection.ltr,
    );
    await tester.tap(find.byKey(const Key('language-toggle')));
    await tester.pumpAndSettle();

    expect(find.text('مرحباً بعودتك'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.text('مرحباً بعودتك'))),
      TextDirection.rtl,
    );
    expect(preferences.getString(localePreferenceKey), 'ar');
  });

  testWidgets('representative Arabic labels render without overflow', (
    tester,
  ) async {
    final preferences = await mockPreferences({localePreferenceKey: 'ar'});
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(testApp(preferences));
    await signInToMockApp(tester);

    expect(find.text('العناصر المرمية اليوم'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('top bar keeps its positions and logo returns to dashboard', (
    tester,
  ) async {
    final preferences = await mockPreferences({localePreferenceKey: 'en'});
    await tester.pumpWidget(testApp(preferences));
    await signInToMockApp(tester);

    final logoBefore = tester.getCenter(
      find.byKey(const Key('dashboard-logo-button')),
    );
    final themeBefore = tester.getCenter(find.byKey(const Key('theme-toggle')));
    final languageBefore = tester.getCenter(
      find.byKey(const Key('language-toggle')),
    );
    expect(logoBefore.dx, lessThan(themeBefore.dx));
    expect(themeBefore.dx, lessThan(languageBefore.dx));

    await tester.tap(find.byKey(const Key('language-toggle')));
    await tester.pumpAndSettle();

    expect(
      tester.getCenter(find.byKey(const Key('dashboard-logo-button'))).dx,
      logoBefore.dx,
    );
    expect(
      tester.getCenter(find.byKey(const Key('theme-toggle'))).dx,
      themeBefore.dx,
    );
    expect(
      tester.getCenter(find.byKey(const Key('language-toggle'))).dx,
      languageBefore.dx,
    );

    await tester.tap(find.byIcon(Icons.delete_outline).last);
    await tester.pump();
    expect(
      tester.widget<Text>(find.byKey(const Key('app-bar-title'))).data,
      'السلال',
    );

    await tester.tap(find.byKey(const Key('dashboard-logo-button')));
    await tester.pump();
    expect(
      tester.widget<Text>(find.byKey(const Key('app-bar-title'))).data,
      'لوحة التحكم',
    );
  });

  testWidgets('dashboard works in both languages and both themes', (
    tester,
  ) async {
    for (final locale in ['en', 'ar']) {
      for (final mode in ['light', 'dark']) {
        final preferences = await mockPreferences({
          localePreferenceKey: locale,
          themePreferenceKey: mode,
        });
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(preferences),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              themeMode: mode == 'dark' ? ThemeMode.dark : ThemeMode.light,
              locale: Locale(locale),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: const MainShell(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(MainShell), findsOneWidget);
        expect(
          find.text(locale == 'ar' ? 'توزيع النفايات' : 'Waste distribution'),
          findsOneWidget,
        );
        expect(
          Theme.of(tester.element(find.byType(Scaffold).first)).brightness,
          mode == 'dark' ? Brightness.dark : Brightness.light,
        );
        expect(tester.takeException(), isNull);
      }
    }
  });
}
