import 'dart:async';

import '../domain/waste.dart';
import 'wisbin_repository.dart';

class MockWisbinRepository implements WisbinRepository {
  final _changes = StreamController<void>.broadcast();
  final List<BinStatus> _bins = [...bins];
  final List<BinReading> _readings = [...readings];
  final List<WisbinAlert> _alerts = [...sampleAlerts];
  final Map<String, DeviceCommand> _commands = {};

  static const device = WisbinDevice(
    id: 'mock-device',
    code: 'WISBIN_MOCK_001',
    displayName: 'WISBIN',
    state: DeviceState.online,
  );

  static const bins = <BinStatus>[
    BinStatus(
      id: 'mock-bin-1',
      deviceId: 'mock-device',
      type: WasteType.metal,
      fillPercent: 42,
    ),
    BinStatus(
      id: 'mock-bin-2',
      deviceId: 'mock-device',
      type: WasteType.plastic,
      fillPercent: 76,
    ),
    BinStatus(
      id: 'mock-bin-3',
      deviceId: 'mock-device',
      type: WasteType.paper,
      fillPercent: 58,
    ),
    BinStatus(
      id: 'mock-bin-4',
      deviceId: 'mock-device',
      type: WasteType.other,
      fillPercent: 84,
    ),
  ];

  static final events = <WasteEvent>[
    WasteEvent(
      type: WasteType.metal,
      binNumber: 1,
      confidencePercent: 98,
      minutesAgo: 3,
    ),
    WasteEvent(
      type: WasteType.plastic,
      binNumber: 2,
      confidencePercent: 94,
      minutesAgo: 8,
    ),
    WasteEvent(
      type: WasteType.paper,
      binNumber: 3,
      confidencePercent: 91,
      minutesAgo: 14,
    ),
    WasteEvent(
      type: WasteType.other,
      binNumber: 4,
      confidencePercent: 73,
      minutesAgo: 21,
    ),
    WasteEvent(
      type: WasteType.plastic,
      binNumber: 2,
      confidencePercent: 96,
      minutesAgo: 29,
    ),
    WasteEvent(
      type: WasteType.metal,
      binNumber: 1,
      confidencePercent: 89,
      minutesAgo: 37,
    ),
  ];

  static final readings = <BinReading>[
    BinReading(
      id: 'reading-1',
      binId: 'mock-bin-1',
      fillPercent: 42,
      sensorStatus: 'ok',
      readingAt: _mockTime,
    ),
    BinReading(
      id: 'reading-2',
      binId: 'mock-bin-2',
      fillPercent: 76,
      sensorStatus: 'ok',
      readingAt: _mockTime,
    ),
    BinReading(
      id: 'reading-3',
      binId: 'mock-bin-3',
      fillPercent: 58,
      sensorStatus: 'ok',
      readingAt: _mockTime,
    ),
    BinReading(
      id: 'reading-4',
      binId: 'mock-bin-4',
      fillPercent: 84,
      sensorStatus: 'ok',
      readingAt: _mockTime,
    ),
  ];

  static final _mockTime = DateTime.utc(2026, 8, 11, 12);
  static final sampleAlerts = <WisbinAlert>[
    WisbinAlert(
      id: 'mock-alert-1',
      deviceId: 'mock-device',
      binId: 'mock-bin-4',
      alertType: 'high_fill',
      severity: AlertSeverity.warning,
      messageKey: 'alerts.high_fill',
      details: {'fill_percent': 84, 'bin_number': 4},
      status: AlertStatus.active,
      createdAt: _mockTime,
    ),
    WisbinAlert(
      id: 'mock-alert-2',
      deviceId: 'mock-device',
      alertType: 'low_confidence',
      severity: AlertSeverity.info,
      messageKey: 'alerts.low_confidence',
      details: {'confidence': 0.73},
      status: AlertStatus.active,
      createdAt: _mockTime,
      acknowledgedAt: _mockTime,
    ),
  ];

  static const distribution = <WasteType, int>{
    WasteType.metal: 24,
    WasteType.plastic: 38,
    WasteType.paper: 26,
    WasteType.other: 12,
  };

  @override
  Future<WisbinDevice?> loadDevice() async => device;
  @override
  Future<List<BinStatus>> loadBins(String deviceId) async =>
      List.unmodifiable(_bins);
  @override
  Future<List<WasteEvent>> loadRecentWasteEvents(
    String deviceId, {
    int limit = 100,
  }) async => events.take(limit).toList();
  @override
  Future<List<BinReading>> loadRecentBinReadings(
    List<String> binIds, {
    int limit = 100,
  }) async => _readings
      .where((item) => binIds.contains(item.binId))
      .take(limit)
      .toList();
  @override
  Future<List<WisbinAlert>> loadAlerts(String deviceId) async =>
      List.unmodifiable(
        _alerts.where(
          (alert) =>
              alert.status == AlertStatus.active &&
              alert.acknowledgedAt == null,
        ),
      );

  @override
  Future<void> markBinEmptied(BinStatus bin) async {
    final index = _bins.indexWhere(
      (item) => item.id == bin.id && item.deviceId == bin.deviceId,
    );
    if (index < 0) throw StateError('Bin not found');
    final emptiedAt = DateTime.now();
    final current = _bins[index];
    _bins[index] = BinStatus(
      id: current.id,
      deviceId: current.deviceId,
      type: current.type,
      fillPercent: 0,
      alertThresholdPercent: current.alertThresholdPercent,
      lastEmptiedAt: emptiedAt,
      lastReadingAt: emptiedAt,
      isActive: current.isActive,
    );
    _readings.insert(
      0,
      BinReading(
        id: 'empty-reading-${emptiedAt.microsecondsSinceEpoch}',
        binId: current.id,
        fillPercent: 0,
        sensorStatus: 'ok',
        readingAt: emptiedAt,
      ),
    );
    for (var alertIndex = 0; alertIndex < _alerts.length; alertIndex += 1) {
      final alert = _alerts[alertIndex];
      if (alert.binId == current.id &&
          alert.alertType == 'high_fill' &&
          alert.status == AlertStatus.active) {
        _alerts[alertIndex] = WisbinAlert(
          id: alert.id,
          deviceId: alert.deviceId,
          binId: alert.binId,
          alertType: alert.alertType,
          severity: alert.severity,
          messageKey: alert.messageKey,
          details: {...alert.details, 'fill_percent': 0},
          status: AlertStatus.resolved,
          createdAt: alert.createdAt,
          acknowledgedAt: alert.acknowledgedAt,
        );
      }
    }
    _changes.add(null);
  }

  @override
  Future<void> acknowledgeAlert(String alertId) async {
    final index = _alerts.indexWhere((alert) => alert.id == alertId);
    if (index < 0) throw StateError('Alert not found');
    final alert = _alerts[index];
    _alerts[index] = WisbinAlert(
      id: alert.id,
      deviceId: alert.deviceId,
      binId: alert.binId,
      alertType: alert.alertType,
      severity: alert.severity,
      messageKey: alert.messageKey,
      details: alert.details,
      status: alert.status,
      createdAt: alert.createdAt,
      acknowledgedAt: DateTime.now(),
    );
    _changes.add(null);
  }

  @override
  Future<DeviceCommand> createCommand(DeviceCommandRequest request) async {
    request.validate();
    final existing = _commands.values
        .where(
          (item) =>
              item.deviceId == request.deviceId &&
              item.requestId == request.requestId,
        )
        .firstOrNull;
    if (existing != null) return existing;
    final command = DeviceCommand(
      id: 'mock-command-${_commands.length + 1}',
      deviceId: request.deviceId,
      type: request.type,
      status: DeviceCommandStatus.queued,
      requestId: request.requestId,
      createdAt: DateTime.now(),
      expiresAt: DateTime.now().add(request.expiresIn),
      parameters: request.parameters,
    );
    _commands[command.id] = command;
    _changes.add(null);
    return command;
  }

  @override
  Future<DeviceCommand?> loadCommand(String commandId) async =>
      _commands[commandId];
  @override
  Stream<void> watchChanges() => _changes.stream;
  @override
  Future<void> dispose() => _changes.close();
}
