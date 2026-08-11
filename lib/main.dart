import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'config/app_config.dart';
import 'state/preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const config = AppConfig.fromEnvironment();
  var configurationError = config.validate();
  if (configurationError == null &&
      config.repositoryMode == RepositoryMode.supabase) {
    try {
      await Supabase.initialize(
        url: config.supabaseUrl,
        publishableKey: config.supabasePublishableKey,
      );
    } catch (_) {
      configurationError = 'supabase_initialization_failed';
    }
  }
  final preferences = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(config),
        startupConfigurationErrorProvider.overrideWithValue(configurationError),
        sharedPreferencesProvider.overrideWithValue(preferences),
      ],
      child: const WisbinApp(),
    ),
  );
}
