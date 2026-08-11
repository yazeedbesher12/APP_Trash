enum WasteType { metal, plastic, paper, other }

extension WasteTypeBinMapping on WasteType {
  int get binNumber => switch (this) {
    WasteType.metal => 1,
    WasteType.plastic => 2,
    WasteType.paper => 3,
    WasteType.other => 4,
  };

  static WasteType forBin(int binNumber) => switch (binNumber) {
    1 => WasteType.metal,
    2 => WasteType.plastic,
    3 => WasteType.paper,
    4 => WasteType.other,
    _ => throw ArgumentError.value(binNumber, 'binNumber', 'Must be 1–4'),
  };

  static WasteType parse(String value) {
    final type = WasteType.values
        .where((item) => item.name == value)
        .firstOrNull;
    if (type == null) {
      throw FormatException('Unsupported waste category');
    }
    return type;
  }
}

enum DeviceState { online, offline, busy, maintenance, error }

class WisbinDevice {
  const WisbinDevice({
    required this.id,
    required this.code,
    required this.displayName,
    required this.state,
    this.lastHeartbeatAt,
    this.firmwareVersion,
    this.gatewayVersion,
    this.lastKnownError,
  });

  final String id;
  final String code;
  final String displayName;
  final DeviceState state;
  final DateTime? lastHeartbeatAt;
  final String? firmwareVersion;
  final String? gatewayVersion;
  final String? lastKnownError;
}

class BinStatus {
  const BinStatus({
    required this.type,
    required this.fillPercent,
    this.id = '',
    this.deviceId = '',
    this.alertThresholdPercent = 80,
    this.lastEmptiedAt,
    this.lastReadingAt,
    this.isActive = true,
  });

  final String id;
  final String deviceId;
  final WasteType type;
  final int fillPercent;
  final int alertThresholdPercent;
  final DateTime? lastEmptiedAt;
  final DateTime? lastReadingAt;
  final bool isActive;
  int get number => type.binNumber;
}

class WasteEvent {
  WasteEvent({
    required this.type,
    required this.binNumber,
    required this.confidencePercent,
    required this.minutesAgo,
    this.id = '',
    this.deviceId = '',
    this.succeeded = true,
    this.occurredAt,
  }) : assert(
         binNumber == type.binNumber,
         'Waste events must use the canonical WISBIN category-to-bin mapping.',
       );

  final String id;
  final String deviceId;
  final WasteType type;
  final int binNumber;
  final int confidencePercent;
  final int minutesAgo;
  final bool succeeded;
  final DateTime? occurredAt;
}

class BinReading {
  const BinReading({
    required this.id,
    required this.binId,
    required this.fillPercent,
    required this.sensorStatus,
    required this.readingAt,
  });
  final String id;
  final String binId;
  final int fillPercent;
  final String sensorStatus;
  final DateTime readingAt;
}

enum AlertSeverity { info, warning, critical }

enum AlertStatus { active, resolved }

class WisbinAlert {
  const WisbinAlert({
    required this.id,
    required this.deviceId,
    required this.alertType,
    required this.severity,
    required this.messageKey,
    required this.details,
    required this.status,
    required this.createdAt,
    this.binId,
    this.acknowledgedAt,
  });
  final String id;
  final String deviceId;
  final String? binId;
  final String alertType;
  final AlertSeverity severity;
  final String messageKey;
  final Map<String, dynamic> details;
  final AlertStatus status;
  final DateTime createdAt;
  final DateTime? acknowledgedAt;
}

enum DeviceCommandType {
  returnHome('return_home'),
  moveToBin('move_to_bin'),
  runDcMotor('run_dc_motor'),
  restartController('restart_controller'),
  emergencyStop('emergency_stop');

  const DeviceCommandType(this.databaseValue);
  final String databaseValue;
}

enum DeviceCommandStatus {
  queued,
  claimed,
  running,
  succeeded,
  failed,
  cancelled,
}

class DeviceCommandRequest {
  DeviceCommandRequest({
    required this.deviceId,
    required this.type,
    required this.requestId,
    this.parameters = const {},
    this.expiresIn = const Duration(minutes: 5),
  }) {
    validate();
  }

  final String deviceId;
  final DeviceCommandType type;
  final String requestId;
  final Map<String, dynamic> parameters;
  final Duration expiresIn;

  void validate() {
    if (requestId.length < 8 || requestId.length > 128) {
      throw ArgumentError.value(
        requestId,
        'requestId',
        'Must contain 8–128 characters',
      );
    }
    if (expiresIn <= Duration.zero || expiresIn > const Duration(minutes: 10)) {
      throw ArgumentError.value(
        expiresIn,
        'expiresIn',
        'Must be between 1 second and 10 minutes',
      );
    }
    switch (type) {
      case DeviceCommandType.returnHome:
      case DeviceCommandType.restartController:
      case DeviceCommandType.emergencyStop:
        if (parameters.isNotEmpty) {
          throw ArgumentError('This command accepts no parameters');
        }
      case DeviceCommandType.moveToBin:
        if (parameters.length != 1 || parameters['bin_number'] is! int) {
          throw ArgumentError('move_to_bin requires one integer bin_number');
        }
        WasteTypeBinMapping.forBin(parameters['bin_number'] as int);
      case DeviceCommandType.runDcMotor:
        final duration = parameters['duration_ms'];
        if (parameters.length != 1 ||
            duration is! int ||
            duration < 1 ||
            duration > 30000) {
          throw ArgumentError(
            'run_dc_motor requires duration_ms between 1 and 30000',
          );
        }
    }
  }
}

class DeviceCommand {
  const DeviceCommand({
    required this.id,
    required this.deviceId,
    required this.type,
    required this.status,
    required this.requestId,
    required this.createdAt,
    required this.expiresAt,
    this.parameters = const {},
    this.resultDetails,
    this.errorMessage,
  });
  final String id;
  final String deviceId;
  final DeviceCommandType type;
  final DeviceCommandStatus status;
  final String requestId;
  final DateTime createdAt;
  final DateTime expiresAt;
  final Map<String, dynamic> parameters;
  final Map<String, dynamic>? resultDetails;
  final String? errorMessage;
}

class WisbinSnapshot {
  const WisbinSnapshot({
    required this.device,
    required this.bins,
    required this.events,
    required this.readings,
    required this.alerts,
  });
  final WisbinDevice? device;
  final List<BinStatus> bins;
  final List<WasteEvent> events;
  final List<BinReading> readings;
  final List<WisbinAlert> alerts;
}
