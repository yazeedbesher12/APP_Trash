import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/waste.dart';
import 'wisbin_repository.dart';

class SupabaseWisbinRepository implements WisbinRepository {
  SupabaseWisbinRepository(this._client);

  final SupabaseClient _client;
  final _changes = StreamController<void>.broadcast();
  RealtimeChannel? _channel;

  @override
  Future<WisbinDevice?> loadDevice() async {
    final row = await _client
        .from('devices')
        .select()
        .eq('is_active', true)
        .order('created_at')
        .limit(1)
        .maybeSingle();
    return row == null ? null : _device(row);
  }

  @override
  Future<List<BinStatus>> loadBins(String deviceId) async {
    final rows = await _client
        .from('bins')
        .select()
        .eq('device_id', deviceId)
        .eq('is_active', true)
        .order('bin_number', ascending: true);
    final bins = rows.map(_bin).toList(growable: false);
    for (var index = 0; index < bins.length; index += 1) {
      if (bins[index].number != index + 1) {
        throw const FormatException(
          'Supabase returned an invalid WISBIN bin mapping',
        );
      }
    }
    return bins;
  }

  @override
  Future<List<WasteEvent>> loadRecentWasteEvents(
    String deviceId, {
    int limit = 100,
  }) async {
    final rows = await _client
        .from('waste_events')
        .select()
        .eq('device_id', deviceId)
        .order('classified_at', ascending: false)
        .limit(limit);
    return rows.map(_event).toList(growable: false);
  }

  @override
  Future<List<BinReading>> loadRecentBinReadings(
    List<String> binIds, {
    int limit = 100,
  }) async {
    if (binIds.isEmpty) return const [];
    final rows = await _client
        .from('bin_readings')
        .select()
        .inFilter('bin_id', binIds)
        .order('reading_at', ascending: false)
        .limit(limit);
    return rows.map(_reading).toList(growable: false);
  }

  @override
  Future<List<WisbinAlert>> loadAlerts(String deviceId) async {
    final rows = await _client
        .from('alerts')
        .select()
        .eq('device_id', deviceId)
        .eq('status', 'active')
        .isFilter('acknowledged_at', null)
        .order('created_at', ascending: false);
    return rows.map(_alert).toList(growable: false);
  }

  @override
  Future<void> markBinEmptied(BinStatus bin) async {
    final session = _client.auth.currentSession;
    if (session == null) {
      throw StateError('An authenticated administrator is required');
    }
    final idempotencyKey =
        'empty-${bin.id}-${DateTime.now().toUtc().microsecondsSinceEpoch}';
    final response = await _client.functions.invoke(
      'mark-bin-emptied',
      headers: {'Authorization': 'Bearer ${session.accessToken}'},
      body: {
        'device_id': bin.deviceId,
        'bin_id': bin.id,
        'idempotency_key': idempotencyKey,
      },
    );
    if (response.status < 200 || response.status >= 300) {
      throw StateError('The bin could not be marked as emptied');
    }
  }

  @override
  Future<void> acknowledgeAlert(String alertId) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('An authenticated administrator is required');
    }
    await _client
        .from('alerts')
        .update({
          'acknowledged_at': DateTime.now().toUtc().toIso8601String(),
          'acknowledged_by': userId,
        })
        .eq('id', alertId);
  }

  @override
  Future<DeviceCommand> createCommand(DeviceCommandRequest request) async {
    request.validate();
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('An authenticated administrator is required');
    }
    final row = await _client
        .from('device_commands')
        .upsert(
          {
            'device_id': request.deviceId,
            'command_type': request.type.databaseValue,
            'parameters': request.parameters,
            'requested_by': userId,
            'request_id': request.requestId,
            'expires_at': DateTime.now()
                .toUtc()
                .add(request.expiresIn)
                .toIso8601String(),
          },
          onConflict: 'device_id,request_id',
          ignoreDuplicates: true,
        )
        .select()
        .maybeSingle();
    if (row != null) return _command(row);
    final existing = await _client
        .from('device_commands')
        .select()
        .eq('device_id', request.deviceId)
        .eq('request_id', request.requestId)
        .single();
    return _command(existing);
  }

  @override
  Future<DeviceCommand?> loadCommand(String commandId) async {
    final row = await _client
        .from('device_commands')
        .select()
        .eq('id', commandId)
        .maybeSingle();
    return row == null ? null : _command(row);
  }

  @override
  Stream<void> watchChanges() {
    if (_channel == null) {
      final channel = _client.channel('wisbin-admin-live');
      for (final table in [
        'devices',
        'bins',
        'waste_events',
        'alerts',
        'device_commands',
      ]) {
        channel.onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: table,
          callback: (_) {
            if (!_changes.isClosed) {
              _changes.add(null);
            }
          },
        );
      }
      channel.subscribe();
      _channel = channel;
    }
    return _changes.stream;
  }

  @override
  Future<void> dispose() async {
    final channel = _channel;
    _channel = null;
    if (channel != null) await _client.removeChannel(channel);
    await _changes.close();
  }

  static WisbinDevice _device(Map<String, dynamic> row) => WisbinDevice(
    id: row['id'] as String,
    code: row['device_code'] as String,
    displayName: row['display_name'] as String,
    state: DeviceState.values.byName(row['state'] as String),
    lastHeartbeatAt: _optionalDate(row['last_heartbeat_at']),
    firmwareVersion: row['firmware_version'] as String?,
    gatewayVersion: row['gateway_version'] as String?,
    lastKnownError: row['last_known_error'] as String?,
  );

  static BinStatus _bin(Map<String, dynamic> row) {
    final type = WasteTypeBinMapping.parse(row['waste_type'] as String);
    final number = row['bin_number'] as int;
    if (number != type.binNumber) {
      throw const FormatException('Invalid category-to-bin mapping');
    }
    return BinStatus(
      id: row['id'] as String,
      deviceId: row['device_id'] as String,
      type: type,
      fillPercent: (row['current_fill_percent'] as num).round(),
      alertThresholdPercent: (row['alert_threshold_percent'] as num).round(),
      lastEmptiedAt: _optionalDate(row['last_emptied_at']),
      lastReadingAt: _optionalDate(row['last_reading_at']),
      isActive: row['is_active'] as bool,
    );
  }

  static WasteEvent _event(Map<String, dynamic> row) {
    final type = WasteTypeBinMapping.parse(row['waste_type'] as String);
    final occurredAt = DateTime.parse(row['classified_at'] as String).toLocal();
    final minutes = DateTime.now()
        .difference(occurredAt)
        .inMinutes
        .clamp(0, 999999);
    return WasteEvent(
      id: row['id'] as String,
      deviceId: row['device_id'] as String,
      type: type,
      binNumber: type.binNumber,
      confidencePercent: ((row['ai_confidence'] as num) * 100).round(),
      minutesAgo: minutes,
      succeeded: row['succeeded'] as bool,
      occurredAt: occurredAt,
    );
  }

  static BinReading _reading(Map<String, dynamic> row) => BinReading(
    id: row['id'] as String,
    binId: row['bin_id'] as String,
    fillPercent: (row['fill_percent'] as num).round(),
    sensorStatus: row['sensor_status'] as String,
    readingAt: DateTime.parse(row['reading_at'] as String).toLocal(),
  );

  static WisbinAlert _alert(Map<String, dynamic> row) => WisbinAlert(
    id: row['id'] as String,
    deviceId: row['device_id'] as String,
    binId: row['bin_id'] as String?,
    alertType: row['alert_type'] as String,
    severity: AlertSeverity.values.byName(row['severity'] as String),
    messageKey: row['message_key'] as String,
    details: Map<String, dynamic>.from(row['details'] as Map),
    status: AlertStatus.values.byName(row['status'] as String),
    createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
    acknowledgedAt: _optionalDate(row['acknowledged_at']),
  );

  static DeviceCommand _command(Map<String, dynamic> row) => DeviceCommand(
    id: row['id'] as String,
    deviceId: row['device_id'] as String,
    type: DeviceCommandType.values.firstWhere(
      (item) => item.databaseValue == row['command_type'],
    ),
    status: DeviceCommandStatus.values.byName(row['status'] as String),
    requestId: row['request_id'] as String,
    createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
    expiresAt: DateTime.parse(row['expires_at'] as String).toLocal(),
    parameters: Map<String, dynamic>.from(row['parameters'] as Map),
    resultDetails: row['result_details'] == null
        ? null
        : Map<String, dynamic>.from(row['result_details'] as Map),
    errorMessage: row['error_message'] as String?,
  );

  static DateTime? _optionalDate(dynamic value) =>
      value == null ? null : DateTime.parse(value as String).toLocal();
}
