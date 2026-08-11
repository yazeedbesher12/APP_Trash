import 'package:flutter_riverpod/flutter_riverpod.dart';

enum RepositoryMode { mock, supabase }

class AppConfig {
  const AppConfig({
    required this.repositoryMode,
    this.supabaseUrl = '',
    this.supabasePublishableKey = '',
  });

  const AppConfig.fromEnvironment()
    : repositoryMode =
          const String.fromEnvironment(
                'REPOSITORY_MODE',
                defaultValue: 'mock',
              ) ==
              'supabase'
          ? RepositoryMode.supabase
          : RepositoryMode.mock,
      supabaseUrl = const String.fromEnvironment('SUPABASE_URL'),
      supabasePublishableKey = const String.fromEnvironment(
        'SUPABASE_PUBLISHABLE_KEY',
      );

  final RepositoryMode repositoryMode;
  final String supabaseUrl;
  final String supabasePublishableKey;

  String? validate() {
    if (repositoryMode == RepositoryMode.mock) return null;
    final uri = Uri.tryParse(supabaseUrl);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      return 'invalid_supabase_url';
    }
    if (supabasePublishableKey.trim().isEmpty) {
      return 'missing_supabase_publishable_key';
    }
    return null;
  }
}

final appConfigProvider = Provider<AppConfig>(
  (ref) => const AppConfig.fromEnvironment(),
);

final startupConfigurationErrorProvider = Provider<String?>((ref) => null);
