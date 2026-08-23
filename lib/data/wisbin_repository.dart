import '../domain/waste.dart';

abstract interface class WisbinRepository {
  Future<WisbinDevice?> loadDevice();
  Future<List<BinStatus>> loadBins(String deviceId);
  Future<List<WasteEvent>> loadRecentWasteEvents(
    String deviceId, {
    int limit = 100,
  });
  Future<List<BinReading>> loadRecentBinReadings(
    List<String> binIds, {
    int limit = 100,
  });
  Future<List<WisbinAlert>> loadAlerts(String deviceId);
  Future<void> markBinEmptied(BinStatus bin);
  Future<void> acknowledgeAlert(String alertId);
  Future<DeviceCommand> createCommand(DeviceCommandRequest request);
  Future<DeviceCommand?> loadCommand(String commandId);
  Stream<void> watchChanges();
  Future<void> dispose();
}
