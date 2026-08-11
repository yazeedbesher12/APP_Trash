import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../state/preferences.dart';

class QuickPreferenceToggles extends ConsumerWidget {
  const QuickPreferenceToggles({super.key, this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    ref.watch(localeProvider);
    final brightness = Theme.of(context).brightness;
    final isDark =
        themeMode == ThemeMode.dark ||
        (themeMode == ThemeMode.system && brightness == Brightness.dark);
    final l10n = AppLocalizations.of(context);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton.filledTonal(
            key: const Key('theme-toggle'),
            tooltip: l10n.theme,
            onPressed: () => ref
                .read(themeModeProvider.notifier)
                .toggle(MediaQuery.platformBrightnessOf(context)),
            icon: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            ),
          ),
          SizedBox(width: compact ? 4 : 8),
          TextButton(
            key: const Key('language-toggle'),
            onPressed: () => ref.read(localeProvider.notifier).toggle(),
            child: const Text(
              'AR / EN',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

class ThemeSelector extends ConsumerWidget {
  const ThemeSelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final selected = ref.watch(themeModeProvider);
    return SegmentedButton<ThemeMode>(
      segments: [
        ButtonSegment(
          value: ThemeMode.light,
          icon: const Icon(Icons.light_mode_outlined),
          label: Text(l10n.light),
        ),
        ButtonSegment(
          value: ThemeMode.dark,
          icon: const Icon(Icons.dark_mode_outlined),
          label: Text(l10n.dark),
        ),
        ButtonSegment(
          value: ThemeMode.system,
          icon: const Icon(Icons.settings_suggest_outlined),
          label: Text(l10n.system),
        ),
      ],
      selected: {selected},
      onSelectionChanged: (value) =>
          ref.read(themeModeProvider.notifier).setMode(value.first),
      showSelectedIcon: false,
    );
  }
}

class LanguageSelector extends ConsumerWidget {
  const LanguageSelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final selected = ref.watch(localeProvider).languageCode;
    return SegmentedButton<String>(
      segments: [
        ButtonSegment(value: 'en', label: Text(l10n.english)),
        ButtonSegment(value: 'ar', label: Text(l10n.arabic)),
      ],
      selected: {selected},
      onSelectionChanged: (value) =>
          ref.read(localeProvider.notifier).setLocale(Locale(value.first)),
      showSelectedIcon: false,
    );
  }
}
