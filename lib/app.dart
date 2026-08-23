import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'l10n/app_localizations.dart';
import 'config/app_config.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell.dart';
import 'screens/pages.dart';
import 'services/notification_service.dart';
import 'state/authentication.dart';
import 'state/preferences.dart';
import 'theme/app_theme.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

class WisbinApp extends ConsumerStatefulWidget {
  const WisbinApp({super.key});

  @override
  ConsumerState<WisbinApp> createState() => _WisbinAppState();
}

class _WisbinAppState extends ConsumerState<WisbinApp> {
  var _navigationScheduled = false;
  late final NotificationTapCoordinator _notificationTapCoordinator;

  @override
  void initState() {
    super.initState();
    _notificationTapCoordinator = ref.read(notificationTapCoordinatorProvider);
    _notificationTapCoordinator.addListener(_handleNotificationTap);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final notificationService = ref.read(notificationServiceProvider);
      if (notificationService != null) {
        unawaited(_startNotifications(notificationService));
      }
    });
  }

  Future<void> _startNotifications(
    NotificationService notificationService,
  ) async {
    try {
      await notificationService.initialize();
      if (!mounted || !ref.read(notificationProvider)) return;
      await notificationService.requestPermission();
    } catch (_) {
      // Notifications are optional and must never prevent the app from loading.
    }
  }

  @override
  void dispose() {
    _notificationTapCoordinator.removeListener(_handleNotificationTap);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    final locale = ref.watch(localeProvider);
    final auth = ref.watch(adminAuthProvider);
    final coordinator = ref.read(notificationTapCoordinatorProvider);
    if (auth.isAuthorized && coordinator.pendingDestination != null) {
      _schedulePendingNavigation(coordinator);
    }
    return MaterialApp(
      navigatorKey: rootNavigatorKey,
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (context) => AppLocalizations.of(context).appName,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: ref.watch(startupConfigurationErrorProvider) == null
          ? const AuthGate()
          : const ConfigurationErrorScreen(),
    );
  }

  void _handleNotificationTap() {
    if (!mounted || !ref.read(adminAuthProvider).isAuthorized) return;
    _schedulePendingNavigation(_notificationTapCoordinator);
  }

  void _schedulePendingNavigation(NotificationTapCoordinator coordinator) {
    if (_navigationScheduled) return;
    _navigationScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _navigationScheduled = false;
      if (!mounted) return;
      final navigator = rootNavigatorKey.currentState;
      if (navigator == null) return;
      final destination = coordinator.takePendingDestination();
      if (destination == NotificationDestination.alerts) {
        navigator.push(
          MaterialPageRoute<void>(builder: (_) => const AlertsPage()),
        );
      }
    });
  }
}

class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(adminAuthProvider);
    if (auth.isChecking) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(AppLocalizations.of(context).checkingSession),
            ],
          ),
        ),
      );
    }
    return auth.isAuthorized ? const MainShell() : const LoginScreen();
  }
}

class ConfigurationErrorScreen extends StatelessWidget {
  const ConfigurationErrorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.settings_suggest_outlined,
                    size: 48,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.configurationTitle,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(l10n.configurationMissing, textAlign: TextAlign.center),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
