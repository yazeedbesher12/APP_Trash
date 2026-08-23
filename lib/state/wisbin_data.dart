import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../data/mock_repository.dart';
import '../data/supabase_repository.dart';
import '../data/wisbin_repository.dart';
import '../domain/waste.dart';
import 'supabase_client.dart';

final wisbinRepositoryProvider = Provider<WisbinRepository>((ref) {
  final config = ref.watch(appConfigProvider);
  final repository = config.repositoryMode == RepositoryMode.mock
      ? MockWisbinRepository()
      : SupabaseWisbinRepository(ref.watch(supabaseClientProvider));
  ref.onDispose(repository.dispose);
  return repository;
});

class WisbinDataState {
  const WisbinDataState({
    this.snapshot,
    this.isLoading = false,
    this.isRefreshing = false,
    this.isOffline = false,
    this.error,
  });

  final WisbinSnapshot? snapshot;
  final bool isLoading;
  final bool isRefreshing;
  final bool isOffline;
  final Object? error;

  WisbinDataState copyWith({
    WisbinSnapshot? snapshot,
    bool? isLoading,
    bool? isRefreshing,
    bool? isOffline,
    Object? error,
    bool clearError = false,
  }) => WisbinDataState(
    snapshot: snapshot ?? this.snapshot,
    isLoading: isLoading ?? this.isLoading,
    isRefreshing: isRefreshing ?? this.isRefreshing,
    isOffline: isOffline ?? this.isOffline,
    error: clearError ? null : error ?? this.error,
  );
}

final wisbinDataProvider =
    StateNotifierProvider<WisbinDataController, WisbinDataState>((ref) {
      return WisbinDataController(ref.watch(wisbinRepositoryProvider));
    });

class WisbinDataController extends StateNotifier<WisbinDataState> {
  WisbinDataController(this._repository)
    : super(const WisbinDataState(isLoading: true)) {
    _subscription = _repository.watchChanges().listen(
      (_) {
        _realtimeDebounce?.cancel();
        _realtimeDebounce = Timer(const Duration(milliseconds: 250), () {
          refresh(silent: true);
        });
      },
      onError: (_, _) {
        state = state.copyWith(isOffline: true);
      },
    );
    refresh(silent: true);
  }

  final WisbinRepository _repository;
  late final StreamSubscription<void> _subscription;
  Timer? _realtimeDebounce;
  int _request = 0;

  Future<void> refresh({bool silent = false}) async {
    final request = ++_request;
    state = state.copyWith(
      isLoading: state.snapshot == null,
      isRefreshing: !silent && state.snapshot != null,
      clearError: true,
    );
    try {
      final device = await _repository.loadDevice();
      if (device == null) {
        if (request == _request) {
          state = const WisbinDataState(
            snapshot: WisbinSnapshot(
              device: null,
              bins: [],
              events: [],
              readings: [],
              alerts: [],
            ),
          );
        }
        return;
      }
      final results = await Future.wait<Object>([
        _repository.loadBins(device.id),
        _repository.loadRecentWasteEvents(device.id),
        _repository.loadAlerts(device.id),
      ]);
      final bins = results[0] as List<BinStatus>;
      final readings = await _repository.loadRecentBinReadings(
        bins.map((bin) => bin.id).toList(),
      );
      if (request != _request) return;
      state = WisbinDataState(
        snapshot: WisbinSnapshot(
          device: device,
          bins: bins,
          events: results[1] as List<WasteEvent>,
          readings: readings,
          alerts: results[2] as List<WisbinAlert>,
        ),
      );
    } catch (error) {
      if (request != _request) return;
      state = WisbinDataState(
        snapshot: state.snapshot,
        isOffline: state.snapshot != null,
        error: error,
      );
    }
  }

  Future<void> acknowledgeAlert(String alertId) async {
    await _repository.acknowledgeAlert(alertId);
    await refresh(silent: true);
  }

  Future<void> markBinEmptied(BinStatus bin) async {
    await _repository.markBinEmptied(bin);
    await refresh(silent: true);
  }

  Future<DeviceCommand> createCommand(DeviceCommandRequest request) =>
      _repository.createCommand(request);

  Future<DeviceCommand?> loadCommand(String commandId) =>
      _repository.loadCommand(commandId);

  @override
  void dispose() {
    _realtimeDebounce?.cancel();
    _subscription.cancel();
    super.dispose();
  }
}
