import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wisbin/app.dart';
import 'package:wisbin/config/app_config.dart';
import 'package:wisbin/data/auth_service.dart';
import 'package:wisbin/data/mock_repository.dart';
import 'package:wisbin/data/supabase_repository.dart';
import 'package:wisbin/data/wisbin_repository.dart';
import 'package:wisbin/domain/waste.dart';
import 'package:wisbin/l10n/app_localizations.dart';
import 'package:wisbin/screens/main_shell.dart';
import 'package:wisbin/screens/pages.dart';
import 'package:wisbin/state/authentication.dart';
import 'package:wisbin/state/preferences.dart';
import 'package:wisbin/state/supabase_client.dart';
import 'package:wisbin/state/wisbin_data.dart';

class FakeAuthService implements AuthService {
  FakeAuthService({
    this.identity,
    this.rejectCredentials = false,
    this.authorizeOnSignIn = true,
  }) : sessionUserId = identity?.id;
  final changes = StreamController<void>.broadcast();
  AdminIdentity? identity;
  bool rejectCredentials;
  bool authorizeOnSignIn;
  String? sessionUserId;
  String? submittedEmail;
  String? submittedPassword;

  @override
  Stream<void> get authChanges => changes.stream;
  @override
  String? get currentUserId => sessionUserId;
  @override
  Future<AdminIdentity?> loadActiveAdministrator() async => identity;
  @override
  Future<void> signIn(String email, String password) async {
    submittedEmail = email;
    submittedPassword = password;
    if (rejectCredentials) {
      throw const AuthException(
        'Invalid login credentials',
        code: 'invalid_credentials',
      );
    }
    sessionUserId = 'session-user';
    if (authorizeOnSignIn) {
      identity ??= AdminIdentity(id: 'session-user', email: email);
    }
  }

  @override
  Future<void> signOut() async {
    identity = null;
    sessionUserId = null;
  }

  @override
  Future<void> dispose() => changes.close();
}

class FakeWisbinRepository implements WisbinRepository {
  final changes = StreamController<void>.broadcast();
  bool fail = false;
  var device = const WisbinDevice(
    id: 'device-id',
    code: 'TEST_DEVICE',
    displayName: 'Test',
    state: DeviceState.online,
  );
  var bins = const <BinStatus>[
    BinStatus(
      id: 'bin-1',
      deviceId: 'device-id',
      type: WasteType.metal,
      fillPercent: 10,
    ),
    BinStatus(
      id: 'bin-2',
      deviceId: 'device-id',
      type: WasteType.plastic,
      fillPercent: 20,
    ),
    BinStatus(
      id: 'bin-3',
      deviceId: 'device-id',
      type: WasteType.paper,
      fillPercent: 30,
    ),
    BinStatus(
      id: 'bin-4',
      deviceId: 'device-id',
      type: WasteType.other,
      fillPercent: 40,
    ),
  ];
  var events = <WasteEvent>[];
  var alerts = <WisbinAlert>[];

  void _check() {
    if (fail) throw StateError('offline');
  }

  @override
  Future<WisbinDevice?> loadDevice() async {
    _check();
    return device;
  }

  @override
  Future<List<BinStatus>> loadBins(String deviceId) async {
    _check();
    return bins;
  }

  @override
  Future<List<WasteEvent>> loadRecentWasteEvents(
    String deviceId, {
    int limit = 100,
  }) async {
    _check();
    return events;
  }

  @override
  Future<List<BinReading>> loadRecentBinReadings(
    List<String> binIds, {
    int limit = 100,
  }) async {
    _check();
    return const [];
  }

  @override
  Future<List<WisbinAlert>> loadAlerts(String deviceId) async {
    _check();
    return alerts;
  }

  @override
  Future<void> markBinEmptied(BinStatus bin) async {
    bins = [
      for (final item in bins)
        if (item.id == bin.id)
          BinStatus(
            id: item.id,
            deviceId: item.deviceId,
            type: item.type,
            fillPercent: 0,
            alertThresholdPercent: item.alertThresholdPercent,
            lastEmptiedAt: DateTime.now(),
            lastReadingAt: DateTime.now(),
            isActive: item.isActive,
          )
        else
          item,
    ];
  }

  @override
  Future<void> acknowledgeAlert(String alertId) async {}
  @override
  Future<DeviceCommand> createCommand(DeviceCommandRequest request) =>
      throw UnimplementedError();
  @override
  Future<DeviceCommand?> loadCommand(String commandId) async => null;
  @override
  Stream<void> watchChanges() => changes.stream;
  @override
  Future<void> dispose() => changes.close();
}

Future<void> settleAsync() =>
    Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  test('Supabase mode rejects missing public configuration', () {
    const config = AppConfig(repositoryMode: RepositoryMode.supabase);
    expect(config.validate(), isNotNull);
  });

  test(
    'mock authentication can start with an authorized administrator',
    () async {
      final service = MockAuthService(autoLogin: true);

      expect(service.currentUserId, 'mock-admin');
      expect(await service.loadActiveAdministrator(), isNotNull);

      await service.dispose();
    },
  );

  test('email/password authentication reports invalid credentials', () async {
    final service = FakeAuthService(rejectCredentials: true);
    final controller = AdminAuthController(service);
    await settleAsync();
    await controller.signIn('admin@example.com', 'wrong-password');

    expect(service.submittedEmail, 'admin@example.com');
    expect(service.submittedPassword, 'wrong-password');
    expect(controller.state.failure, AuthFailureKind.invalidCredentials);
    controller.dispose();
    await service.dispose();
  });

  test(
    'a session without an active administrator profile is rejected',
    () async {
      final service = FakeAuthService(authorizeOnSignIn: false);
      final controller = AdminAuthController(service);
      await settleAsync();
      await controller.signIn('user@example.com', 'valid-password');

      expect(controller.state.isAuthorized, false);
      expect(controller.state.failure, AuthFailureKind.administratorRequired);
      controller.dispose();
      await service.dispose();
    },
  );

  testWidgets('an active administrator session routes to the main shell', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final service = FakeAuthService(
      identity: const AdminIdentity(id: 'admin', email: 'admin@example.com'),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          authServiceProvider.overrideWithValue(service),
        ],
        child: const WisbinApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(MainShell), findsOneWidget);
    await service.dispose();
  });

  test(
    'repository mode switches between mock and Supabase implementations',
    () {
      final mockContainer = ProviderContainer(
        overrides: [
          appConfigProvider.overrideWithValue(
            const AppConfig(repositoryMode: RepositoryMode.mock),
          ),
        ],
      );
      expect(
        mockContainer.read(wisbinRepositoryProvider),
        isA<MockWisbinRepository>(),
      );
      mockContainer.dispose();

      final supabaseContainer = ProviderContainer(
        overrides: [
          appConfigProvider.overrideWithValue(
            const AppConfig(
              repositoryMode: RepositoryMode.supabase,
              supabaseUrl: 'https://example.supabase.co',
              supabasePublishableKey: 'placeholder-publishable-key',
            ),
          ),
          supabaseClientProvider.overrideWithValue(
            SupabaseClient(
              'https://example.supabase.co',
              'placeholder-publishable-key',
            ),
          ),
        ],
      );
      expect(
        supabaseContainer.read(wisbinRepositoryProvider),
        isA<SupabaseWisbinRepository>(),
      );
      supabaseContainer.dispose();
    },
  );

  test('realtime notifications refresh repository state', () async {
    final repository = FakeWisbinRepository();
    final controller = WisbinDataController(repository);
    await settleAsync();
    expect(controller.state.snapshot?.events, isEmpty);

    repository.events = [
      WasteEvent(
        type: WasteType.metal,
        binNumber: 1,
        confidencePercent: 99,
        minutesAgo: 0,
      ),
    ];
    repository.changes.add(null);
    await Future<void>.delayed(const Duration(milliseconds: 350));

    expect(controller.state.snapshot?.events, hasLength(1));
    controller.dispose();
    await repository.dispose();
  });

  test(
    'data controller exposes initial error and retained-data offline states',
    () async {
      final repository = FakeWisbinRepository()..fail = true;
      final controller = WisbinDataController(repository);
      expect(controller.state.isLoading, true);
      await settleAsync();
      expect(controller.state.snapshot, isNull);
      expect(controller.state.error, isNotNull);

      repository.fail = false;
      await controller.refresh();
      expect(controller.state.snapshot, isNotNull);
      repository.fail = true;
      await controller.refresh();
      expect(controller.state.isOffline, true);
      expect(controller.state.snapshot, isNotNull);
      controller.dispose();
      await repository.dispose();
    },
  );

  test('mock alerts can be acknowledged', () async {
    final repository = MockWisbinRepository();
    await repository.acknowledgeAlert('mock-alert-1');
    final alerts = await repository.loadAlerts('mock-device');
    expect(alerts.where((alert) => alert.id == 'mock-alert-1'), isEmpty);
    await repository.dispose();
  });

  test(
    'marking a mock bin empty resets its level and resolves its alert',
    () async {
      final repository = MockWisbinRepository();
      final bin = (await repository.loadBins('mock-device')).last;

      await repository.markBinEmptied(bin);

      final updated = (await repository.loadBins('mock-device')).last;
      final readings = await repository.loadRecentBinReadings([bin.id]);
      final alerts = await repository.loadAlerts('mock-device');
      expect(updated.fillPercent, 0);
      expect(updated.lastEmptiedAt, isNotNull);
      expect(readings.first.fillPercent, 0);
      expect(alerts.where((alert) => alert.binId == bin.id), isEmpty);
      await repository.dispose();
    },
  );

  testWidgets('a bin can be confirmed as physically emptied from the UI', (
    tester,
  ) async {
    final repository = MockWisbinRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [wisbinRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: BinsPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Bin 4'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark as emptied'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark as emptied').last);
    await tester.pumpAndSettle();

    expect((await repository.loadBins('mock-device')).last.fillPercent, 0);
    expect(find.text('Fill level: 0%'), findsWidgets);
    await repository.dispose();
  });

  test(
    'safe commands are idempotent and invalid commands are rejected',
    () async {
      final repository = MockWisbinRepository();
      final request = DeviceCommandRequest(
        deviceId: 'mock-device',
        type: DeviceCommandType.moveToBin,
        requestId: 'command-request-001',
        parameters: const {'bin_number': 2},
      );
      final first = await repository.createCommand(request);
      final duplicate = await repository.createCommand(request);
      expect(duplicate.id, first.id);
      expect(
        () => DeviceCommandRequest(
          deviceId: 'mock-device',
          type: DeviceCommandType.moveToBin,
          requestId: 'command-request-002',
          parameters: const {'bin_number': 5},
        ),
        throwsArgumentError,
      );
      await repository.dispose();
    },
  );
}
