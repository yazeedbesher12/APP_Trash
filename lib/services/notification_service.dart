import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../firebase_options.dart';

const wisbinAlertsChannelId = 'wisbin_alerts';
const wisbinAlertsChannelName = 'WISBIN Alerts';
const wisbinAlertsChannelDescription =
    'High-priority WISBIN device and bin alerts';
const wisbinNotificationIcon = 'ic_stat_wisbin';
const wisbinAdminAlertsTopic = 'wisbin_admin_alerts';
const _defaultFirebaseTimeout = Duration(seconds: 8);
const _defaultPlatformTimeout = Duration(seconds: 5);
const _defaultTopicTimeout = Duration(seconds: 10);

class NotificationTimeouts {
  const NotificationTimeouts({
    this.firebase = _defaultFirebaseTimeout,
    this.platform = _defaultPlatformTimeout,
    this.topic = _defaultTopicTimeout,
  });

  final Duration firebase;
  final Duration platform;
  final Duration topic;
}

enum NotificationPermissionState {
  authorized,
  denied,
  provisional,
  unavailable,
}

enum NotificationDestination { alerts }

NotificationPermissionState mapFirebaseAuthorizationStatus(
  AuthorizationStatus status,
) => switch (status) {
  AuthorizationStatus.authorized => NotificationPermissionState.authorized,
  AuthorizationStatus.provisional => NotificationPermissionState.provisional,
  AuthorizationStatus.denied ||
  AuthorizationStatus.notDetermined => NotificationPermissionState.denied,
};

class WisbinPushMessage {
  WisbinPushMessage({
    this.id,
    this.title,
    this.body,
    Map<String, Object?> data = const {},
    this.sentAt,
  }) : data = _sanitizeData(data);

  factory WisbinPushMessage.fromRemoteMessage(RemoteMessage message) {
    return WisbinPushMessage(
      id: _clip(message.messageId, 256),
      title: _clip(message.notification?.title ?? message.data['title'], 256),
      body: _clip(message.notification?.body ?? message.data['body'], 2048),
      data: message.data,
      sentAt: message.sentTime,
    );
  }

  factory WisbinPushMessage.fromLocalPayload(String payload) {
    final decoded = jsonDecode(payload);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Notification payload must be an object.');
    }
    final rawData = decoded['data'];
    return WisbinPushMessage(
      id: decoded['id'],
      title: decoded['title'],
      body: decoded['body'],
      data: rawData is Map<String, dynamic> ? rawData : const {},
      sentAt: decoded['sent_at'] is int
          ? DateTime.fromMillisecondsSinceEpoch(decoded['sent_at'] as int)
          : null,
    );
  }

  final String? id;
  final String? title;
  final String? body;
  final Map<String, String> data;
  final DateTime? sentAt;

  bool get isMeaningful =>
      title?.isNotEmpty == true || body?.isNotEmpty == true || data.isNotEmpty;

  bool get isDisplayable =>
      title?.isNotEmpty == true || body?.isNotEmpty == true;

  String get deduplicationKey {
    if (id?.isNotEmpty == true) return 'id:$id';
    final sortedData = SplayTreeMap<String, String>.from(data);
    return jsonEncode({
      'title': title,
      'body': body,
      'data': sortedData,
      'sent_at': sentAt?.millisecondsSinceEpoch,
    });
  }

  int get localNotificationId => deduplicationKey.hashCode & 0x7fffffff;

  String toLocalPayload() => jsonEncode({
    'id': id,
    'title': title,
    'body': body,
    'data': data,
    'sent_at': sentAt?.millisecondsSinceEpoch,
  });

  static String? _clip(Object? value, int maxLength) {
    if (value is! String) return null;
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    return trimmed.length <= maxLength
        ? trimmed
        : trimmed.substring(0, maxLength);
  }

  static Map<String, String> _sanitizeData(Map<String, Object?> source) {
    final result = <String, String>{};
    for (final entry in source.entries.take(32)) {
      final key = _clip(entry.key, 64);
      final value = _clip(entry.value, 512);
      if (key != null && value != null) result[key] = value;
    }
    return Map.unmodifiable(result);
  }
}

NotificationDestination? destinationForNotification(WisbinPushMessage message) {
  final rawDestination =
      message.data['route'] ??
      message.data['screen'] ??
      message.data['destination'];
  if (rawDestination == null) {
    return message.isMeaningful ? NotificationDestination.alerts : null;
  }
  return switch (rawDestination.trim().toLowerCase()) {
    'alert' ||
    'alerts' ||
    'notification' ||
    'notifications' => NotificationDestination.alerts,
    _ => null,
  };
}

bool shouldPresentBackgroundMessage(
  WisbinPushMessage message, {
  required bool hasSystemNotification,
}) => !hasSystemNotification && message.isDisplayable;

class NotificationTapCoordinator extends ChangeNotifier {
  NotificationDestination? _pendingDestination;
  Map<String, String>? _lastUnhandledPayload;

  NotificationDestination? get pendingDestination => _pendingDestination;
  Map<String, String>? get lastUnhandledPayload => _lastUnhandledPayload;

  void handle(WisbinPushMessage message) {
    final destination = destinationForNotification(message);
    if (destination == null) {
      _lastUnhandledPayload = Map.unmodifiable(message.data);
    } else {
      _pendingDestination = destination;
    }
    notifyListeners();
  }

  NotificationDestination? takePendingDestination() {
    final destination = _pendingDestination;
    _pendingDestination = null;
    return destination;
  }
}

abstract interface class FirebaseBootstrapper {
  Future<void> initialize();
}

class DefaultFirebaseBootstrapper implements FirebaseBootstrapper {
  @override
  Future<void> initialize() async {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
  }
}

abstract interface class MessagingGateway {
  void registerBackgroundHandler();
  Stream<WisbinPushMessage> get foregroundMessages;
  Stream<WisbinPushMessage> get openedMessages;
  Stream<void> get tokenRefreshEvents;
  Future<WisbinPushMessage?> getInitialMessage();
  Future<NotificationPermissionState> requestPermission();
  Future<void> subscribeToTopic(String topic);
}

class FirebaseMessagingGateway implements MessagingGateway {
  FirebaseMessagingGateway([FirebaseMessaging? messaging])
    : _providedMessaging = messaging;

  final FirebaseMessaging? _providedMessaging;
  FirebaseMessaging get _messaging =>
      _providedMessaging ?? FirebaseMessaging.instance;

  @override
  Stream<WisbinPushMessage> get foregroundMessages =>
      FirebaseMessaging.onMessage.map(WisbinPushMessage.fromRemoteMessage);

  @override
  Stream<WisbinPushMessage> get openedMessages => FirebaseMessaging
      .onMessageOpenedApp
      .map(WisbinPushMessage.fromRemoteMessage);

  @override
  Stream<void> get tokenRefreshEvents =>
      _messaging.onTokenRefresh.map<void>((_) {});

  @override
  Future<WisbinPushMessage?> getInitialMessage() async {
    final message = await _messaging.getInitialMessage();
    return message == null
        ? null
        : WisbinPushMessage.fromRemoteMessage(message);
  }

  @override
  void registerBackgroundHandler() {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  }

  @override
  Future<NotificationPermissionState> requestPermission() async {
    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    return mapFirebaseAuthorizationStatus(settings.authorizationStatus);
  }

  @override
  Future<void> subscribeToTopic(String topic) =>
      _messaging.subscribeToTopic(topic);
}

abstract interface class LocalNotificationGateway {
  Future<String?> initialize(ValueChanged<String?> onTap);
  Future<void> createAlertsChannel();
  Future<void> show(WisbinPushMessage message);
}

class FlutterLocalNotificationGateway implements LocalNotificationGateway {
  FlutterLocalNotificationGateway([
    FlutterLocalNotificationsPlugin? notifications,
  ]) : _notifications = notifications ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _notifications;

  static const _channel = AndroidNotificationChannel(
    wisbinAlertsChannelId,
    wisbinAlertsChannelName,
    description: wisbinAlertsChannelDescription,
    importance: Importance.max,
  );

  @override
  Future<String?> initialize(ValueChanged<String?> onTap) async {
    const settings = InitializationSettings(
      android: AndroidInitializationSettings(wisbinNotificationIcon),
    );
    await _notifications.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (response) => onTap(response.payload),
    );
    final launchDetails = await _notifications
        .getNotificationAppLaunchDetails();
    return launchDetails?.didNotificationLaunchApp == true
        ? launchDetails?.notificationResponse?.payload
        : null;
  }

  @override
  Future<void> createAlertsChannel() async {
    await _notifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_channel);
  }

  @override
  Future<void> show(WisbinPushMessage message) {
    return _notifications.show(
      id: message.localNotificationId,
      title: message.title,
      body: message.body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          wisbinAlertsChannelId,
          wisbinAlertsChannelName,
          channelDescription: wisbinAlertsChannelDescription,
          importance: Importance.max,
          priority: Priority.high,
          icon: wisbinNotificationIcon,
        ),
      ),
      payload: message.toLocalPayload(),
    );
  }
}

class NotificationService {
  NotificationService({
    required this._firebase,
    required this._messaging,
    required this._localNotifications,
    required this._tapCoordinator,
    bool Function()? isEnabled,
    this.timeouts = const NotificationTimeouts(),
  }) : _isEnabled = isEnabled ?? _enabledByDefault;

  factory NotificationService.production(
    NotificationTapCoordinator tapCoordinator, {
    bool Function()? isEnabled,
  }) {
    return NotificationService(
      firebase: DefaultFirebaseBootstrapper(),
      messaging: FirebaseMessagingGateway(),
      localNotifications: FlutterLocalNotificationGateway(),
      tapCoordinator: tapCoordinator,
      isEnabled: isEnabled,
    );
  }

  final FirebaseBootstrapper _firebase;
  final MessagingGateway _messaging;
  final LocalNotificationGateway _localNotifications;
  final NotificationTapCoordinator _tapCoordinator;
  final bool Function() _isEnabled;
  final NotificationTimeouts timeouts;
  final _displayedMessages = <String>{};
  final _openedMessages = <String>{};
  final _subscriptions = <StreamSubscription<dynamic>>[];

  Future<void>? _initialization;
  Future<NotificationPermissionState>? _permissionRequest;
  var _firebaseAvailable = false;
  var _topicSubscriptionStarted = false;
  NotificationPermissionState _permissionState =
      NotificationPermissionState.unavailable;

  NotificationPermissionState get permissionState => _permissionState;

  Future<void> initialize() => _initialization ??= _initialize();

  Future<void> _initialize() async {
    try {
      await _firebase.initialize().timeout(timeouts.firebase);
      _firebaseAvailable = true;
    } catch (_) {
      _permissionState = NotificationPermissionState.unavailable;
      return;
    }

    _messaging.registerBackgroundHandler();

    String? initialLocalPayload;
    try {
      initialLocalPayload = await _localNotifications
          .initialize(_handleLocalNotificationTap)
          .timeout(timeouts.platform);
      await _localNotifications.createAlertsChannel().timeout(
        timeouts.platform,
      );
    } catch (_) {
      initialLocalPayload = null;
    }

    _subscriptions.add(
      _messaging.foregroundMessages.listen(
        _handleForegroundMessage,
        onError: (_) {},
      ),
    );
    _subscriptions.add(
      _messaging.openedMessages.listen(_handleOpenedMessage, onError: (_) {}),
    );
    _subscriptions.add(
      _messaging.tokenRefreshEvents.listen((_) {}, onError: (_) {}),
    );

    if (initialLocalPayload != null) {
      _handleLocalNotificationTap(initialLocalPayload);
    }
    unawaited(_loadInitialMessage());
    unawaited(_subscribeToAdminAlertsTopic());
  }

  Future<void> _loadInitialMessage() async {
    try {
      final initialMessage = await _messaging.getInitialMessage().timeout(
        timeouts.platform,
      );
      if (initialMessage != null) _handleOpenedMessage(initialMessage);
    } catch (_) {}
  }

  Future<void> _subscribeToAdminAlertsTopic() async {
    if (_topicSubscriptionStarted) return;
    _topicSubscriptionStarted = true;
    try {
      await _messaging
          .subscribeToTopic(wisbinAdminAlertsTopic)
          .timeout(timeouts.topic);
    } catch (_) {
      // Topic delivery is best-effort and must never affect application startup.
    }
  }

  Future<NotificationPermissionState> requestPermission() {
    return _permissionRequest ??= _requestPermission();
  }

  Future<NotificationPermissionState> _requestPermission() async {
    await initialize();
    if (!_firebaseAvailable) {
      return NotificationPermissionState.unavailable;
    }
    try {
      _permissionState = await _messaging.requestPermission().timeout(
        timeouts.platform,
      );
    } catch (_) {
      _permissionState = NotificationPermissionState.unavailable;
    }
    return _permissionState;
  }

  Future<void> _handleForegroundMessage(WisbinPushMessage message) async {
    if (!_isEnabled() ||
        !message.isDisplayable ||
        (_permissionState != NotificationPermissionState.authorized &&
            _permissionState != NotificationPermissionState.provisional) ||
        !_remember(_displayedMessages, message.deduplicationKey)) {
      return;
    }
    try {
      await _localNotifications.show(message);
    } catch (_) {}
  }

  void _handleOpenedMessage(WisbinPushMessage message) {
    if (!message.isMeaningful ||
        !_remember(_openedMessages, message.deduplicationKey)) {
      return;
    }
    _tapCoordinator.handle(message);
  }

  void _handleLocalNotificationTap(String? payload) {
    if (payload == null || payload.length > 16384) return;
    try {
      _handleOpenedMessage(WisbinPushMessage.fromLocalPayload(payload));
    } catch (_) {}
  }

  static bool _remember(Set<String> values, String value) {
    if (!values.add(value)) return false;
    if (values.length > 100) values.remove(values.first);
    return true;
  }

  static bool _enabledByDefault() => true;

  Future<void> dispose() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
  }
}

final notificationServiceProvider = Provider<NotificationService?>((ref) {
  return null;
});

final notificationTapCoordinatorProvider = Provider<NotificationTapCoordinator>(
  (ref) {
    final coordinator = NotificationTapCoordinator();
    ref.onDispose(coordinator.dispose);
    return coordinator;
  },
);

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      ).timeout(_defaultFirebaseTimeout);
    }
    final notification = WisbinPushMessage.fromRemoteMessage(message);
    if (!shouldPresentBackgroundMessage(
      notification,
      hasSystemNotification: message.notification != null,
    )) {
      return;
    }
    final localNotifications = FlutterLocalNotificationGateway();
    await localNotifications
        .initialize((_) {})
        .timeout(_defaultPlatformTimeout);
    await localNotifications.createAlertsChannel().timeout(
      _defaultPlatformTimeout,
    );
    await localNotifications
        .show(notification)
        .timeout(_defaultPlatformTimeout);
  } catch (_) {
    // Background delivery must never crash the host application.
  }
}
