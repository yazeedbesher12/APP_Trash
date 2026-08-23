import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wisbin/app.dart';
import 'package:wisbin/config/app_config.dart';
import 'package:wisbin/services/notification_service.dart';
import 'package:wisbin/state/preferences.dart';

class FakeFirebaseBootstrapper implements FirebaseBootstrapper {
  FakeFirebaseBootstrapper({this.fail = false, this.pending});

  final bool fail;
  final Completer<void>? pending;
  var calls = 0;

  @override
  Future<void> initialize() async {
    calls++;
    if (fail) throw StateError('firebase unavailable');
    await pending?.future;
  }
}

class FakeMessagingGateway implements MessagingGateway {
  final foregroundController = StreamController<WisbinPushMessage>.broadcast(
    sync: true,
  );
  final openedController = StreamController<WisbinPushMessage>.broadcast(
    sync: true,
  );
  final tokenController = StreamController<void>.broadcast(sync: true);

  NotificationPermissionState permission =
      NotificationPermissionState.authorized;
  WisbinPushMessage? initialMessage;
  var backgroundRegistrations = 0;
  var permissionRequests = 0;
  var topicSubscriptionAttempts = 0;
  Object? topicSubscriptionError;
  Completer<void>? pendingTopicSubscription;
  Completer<WisbinPushMessage?>? pendingInitialMessage;

  @override
  Stream<WisbinPushMessage> get foregroundMessages =>
      foregroundController.stream;

  @override
  Stream<WisbinPushMessage> get openedMessages => openedController.stream;

  @override
  Stream<void> get tokenRefreshEvents => tokenController.stream;

  @override
  Future<WisbinPushMessage?> getInitialMessage() async =>
      pendingInitialMessage?.future ?? initialMessage;

  @override
  void registerBackgroundHandler() => backgroundRegistrations++;

  @override
  Future<NotificationPermissionState> requestPermission() async {
    permissionRequests++;
    return permission;
  }

  @override
  Future<void> subscribeToTopic(String topic) async {
    topicSubscriptionAttempts++;
    expect(topic, wisbinAdminAlertsTopic);
    if (topicSubscriptionError != null) throw topicSubscriptionError!;
    await pendingTopicSubscription?.future;
  }

  Future<void> dispose() async {
    await foregroundController.close();
    await openedController.close();
    await tokenController.close();
  }
}

class FakeLocalNotifications implements LocalNotificationGateway {
  String? initialPayload;
  void Function(String?)? onTap;
  var initializeCalls = 0;
  var channelCalls = 0;
  final shown = <WisbinPushMessage>[];

  @override
  Future<void> createAlertsChannel() async => channelCalls++;

  @override
  Future<String?> initialize(void Function(String?) onTap) async {
    initializeCalls++;
    this.onTap = onTap;
    return initialPayload;
  }

  @override
  Future<void> show(WisbinPushMessage message) async => shown.add(message);
}

Future<void> flushEvents() => Future<void>.delayed(Duration.zero);

void main() {
  testWidgets('delayed Firebase initialization cannot block the first frame', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({notificationsPreferenceKey: true});
    final preferences = await SharedPreferences.getInstance();
    final firebasePending = Completer<void>();
    final messaging = FakeMessagingGateway();
    final coordinator = NotificationTapCoordinator();
    final service = NotificationService(
      firebase: FakeFirebaseBootstrapper(pending: firebasePending),
      messaging: messaging,
      localNotifications: FakeLocalNotifications(),
      tapCoordinator: coordinator,
      timeouts: const NotificationTimeouts(
        firebase: Duration(milliseconds: 20),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          appConfigProvider.overrideWithValue(
            const AppConfig(
              repositoryMode: RepositoryMode.mock,
              mockAutoLogin: false,
            ),
          ),
          notificationServiceProvider.overrideWithValue(service),
          notificationTapCoordinatorProvider.overrideWithValue(coordinator),
        ],
        child: const WisbinApp(),
      ),
    );
    await tester.pump();

    expect(find.byKey(const Key('login-button')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pump(const Duration(milliseconds: 25));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('failed Firebase initialization still renders the app', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({notificationsPreferenceKey: true});
    final preferences = await SharedPreferences.getInstance();
    final messaging = FakeMessagingGateway();
    final coordinator = NotificationTapCoordinator();
    final service = NotificationService(
      firebase: FakeFirebaseBootstrapper(fail: true),
      messaging: messaging,
      localNotifications: FakeLocalNotifications(),
      tapCoordinator: coordinator,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          appConfigProvider.overrideWithValue(
            const AppConfig(
              repositoryMode: RepositoryMode.mock,
              mockAutoLogin: false,
            ),
          ),
          notificationServiceProvider.overrideWithValue(service),
          notificationTapCoordinatorProvider.overrideWithValue(coordinator),
        ],
        child: const WisbinApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('login-button')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await service.dispose();
  });

  test('maps all Firebase notification authorization states safely', () {
    expect(
      mapFirebaseAuthorizationStatus(AuthorizationStatus.authorized),
      NotificationPermissionState.authorized,
    );
    expect(
      mapFirebaseAuthorizationStatus(AuthorizationStatus.provisional),
      NotificationPermissionState.provisional,
    );
    expect(
      mapFirebaseAuthorizationStatus(AuthorizationStatus.denied),
      NotificationPermissionState.denied,
    );
    expect(
      mapFirebaseAuthorizationStatus(AuthorizationStatus.notDetermined),
      NotificationPermissionState.denied,
    );
  });

  test('initializes Firebase once and prevents duplicate listeners', () async {
    final firebase = FakeFirebaseBootstrapper();
    final messaging = FakeMessagingGateway();
    final local = FakeLocalNotifications();
    final service = NotificationService(
      firebase: firebase,
      messaging: messaging,
      localNotifications: local,
      tapCoordinator: NotificationTapCoordinator(),
    );

    await service.initialize();
    await service.initialize();

    expect(firebase.calls, 1);
    expect(messaging.backgroundRegistrations, 1);
    expect(local.initializeCalls, 1);
    expect(local.channelCalls, 1);
    expect(messaging.topicSubscriptionAttempts, 1);

    await service.dispose();
    await messaging.dispose();
  });

  test('a pending initial message does not block initialization', () async {
    final messaging = FakeMessagingGateway()
      ..pendingInitialMessage = Completer<WisbinPushMessage?>();
    final service = NotificationService(
      firebase: FakeFirebaseBootstrapper(),
      messaging: messaging,
      localNotifications: FakeLocalNotifications(),
      tapCoordinator: NotificationTapCoordinator(),
      timeouts: const NotificationTimeouts(
        platform: Duration(milliseconds: 20),
      ),
    );

    await expectLater(service.initialize(), completes);
    await service.dispose();
    await messaging.dispose();
  });

  test('failed topic subscription is contained and attempted once', () async {
    final messaging = FakeMessagingGateway()
      ..topicSubscriptionError = StateError('topic unavailable');
    final service = NotificationService(
      firebase: FakeFirebaseBootstrapper(),
      messaging: messaging,
      localNotifications: FakeLocalNotifications(),
      tapCoordinator: NotificationTapCoordinator(),
    );

    await service.initialize();
    await service.initialize();
    await flushEvents();

    expect(messaging.topicSubscriptionAttempts, 1);
    await service.dispose();
    await messaging.dispose();
  });

  test('pending topic subscription does not block initialization', () async {
    final messaging = FakeMessagingGateway()
      ..pendingTopicSubscription = Completer<void>();
    final service = NotificationService(
      firebase: FakeFirebaseBootstrapper(),
      messaging: messaging,
      localNotifications: FakeLocalNotifications(),
      tapCoordinator: NotificationTapCoordinator(),
      timeouts: const NotificationTimeouts(topic: Duration(milliseconds: 20)),
    );

    await expectLater(service.initialize(), completes);
    expect(messaging.topicSubscriptionAttempts, 1);
    await service.dispose();
    await messaging.dispose();
  });

  test(
    'denied permission returns promptly without affecting startup',
    () async {
      final messaging = FakeMessagingGateway()
        ..permission = NotificationPermissionState.denied;
      final service = NotificationService(
        firebase: FakeFirebaseBootstrapper(),
        messaging: messaging,
        localNotifications: FakeLocalNotifications(),
        tapCoordinator: NotificationTapCoordinator(),
      );

      await service.initialize();
      expect(
        await service.requestPermission(),
        NotificationPermissionState.denied,
      );
      await service.dispose();
      await messaging.dispose();
    },
  );

  test('contains Firebase initialization failure without throwing', () async {
    final messaging = FakeMessagingGateway();
    final service = NotificationService(
      firebase: FakeFirebaseBootstrapper(fail: true),
      messaging: messaging,
      localNotifications: FakeLocalNotifications(),
      tapCoordinator: NotificationTapCoordinator(),
    );

    await expectLater(service.initialize(), completes);
    expect(
      await service.requestPermission(),
      NotificationPermissionState.unavailable,
    );
    expect(messaging.permissionRequests, 0);

    await service.dispose();
    await messaging.dispose();
  });

  test('shows one foreground notification and rejects its duplicate', () async {
    final messaging = FakeMessagingGateway();
    final local = FakeLocalNotifications();
    final service = NotificationService(
      firebase: FakeFirebaseBootstrapper(),
      messaging: messaging,
      localNotifications: local,
      tapCoordinator: NotificationTapCoordinator(),
    );
    await service.initialize();
    await service.requestPermission();
    final message = WisbinPushMessage(
      id: 'foreground-1',
      title: 'Bin alert',
      body: 'Bin 1 needs attention',
      data: const {'route': 'alerts'},
    );

    messaging.foregroundController.add(message);
    messaging.foregroundController.add(message);
    await flushEvents();

    expect(local.shown, hasLength(1));
    await service.dispose();
    await messaging.dispose();
  });

  test('malformed messages are ignored safely', () async {
    final messaging = FakeMessagingGateway();
    final local = FakeLocalNotifications();
    final coordinator = NotificationTapCoordinator();
    final service = NotificationService(
      firebase: FakeFirebaseBootstrapper(),
      messaging: messaging,
      localNotifications: local,
      tapCoordinator: coordinator,
    );
    await service.initialize();
    await service.requestPermission();

    messaging.foregroundController.add(WisbinPushMessage());
    local.onTap?.call('{not-json');
    await flushEvents();

    expect(local.shown, isEmpty);
    expect(coordinator.pendingDestination, isNull);
    await service.dispose();
    await messaging.dispose();
  });

  test('routes initial and opened notifications to Alerts only once', () async {
    final messaging = FakeMessagingGateway();
    final coordinator = NotificationTapCoordinator();
    final message = WisbinPushMessage(
      id: 'opened-1',
      data: const {'route': 'alerts'},
    );
    messaging.initialMessage = message;
    final service = NotificationService(
      firebase: FakeFirebaseBootstrapper(),
      messaging: messaging,
      localNotifications: FakeLocalNotifications(),
      tapCoordinator: coordinator,
    );

    await service.initialize();
    await flushEvents();
    expect(coordinator.pendingDestination, NotificationDestination.alerts);
    expect(
      coordinator.takePendingDestination(),
      NotificationDestination.alerts,
    );

    messaging.openedController.add(message);
    await flushEvents();
    expect(coordinator.pendingDestination, isNull);

    await service.dispose();
    await messaging.dispose();
  });

  test('preserves an unsupported tap payload in memory', () {
    final coordinator = NotificationTapCoordinator();
    coordinator.handle(
      WisbinPushMessage(
        id: 'unsupported-1',
        data: const {'route': 'unknown', 'alert_id': 'alert-1'},
      ),
    );

    expect(coordinator.pendingDestination, isNull);
    expect(coordinator.lastUnhandledPayload?['alert_id'], 'alert-1');
  });

  test('background policy avoids system-notification duplicates', () {
    final message = WisbinPushMessage(title: 'Alert', body: 'Needs attention');
    expect(
      shouldPresentBackgroundMessage(message, hasSystemNotification: false),
      true,
    );
    expect(
      shouldPresentBackgroundMessage(message, hasSystemNotification: true),
      false,
    );
    expect(
      shouldPresentBackgroundMessage(
        WisbinPushMessage(),
        hasSystemNotification: false,
      ),
      false,
    );
  });
}
