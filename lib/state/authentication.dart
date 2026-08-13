import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/app_config.dart';
import '../data/auth_service.dart';
import 'supabase_client.dart';

enum AuthFailureKind {
  invalidCredentials,
  administratorRequired,
  network,
  unknown,
}

class AdminAuthState {
  const AdminAuthState._({
    required this.isChecking,
    this.administrator,
    this.failure,
  });

  const AdminAuthState.checking() : this._(isChecking: true);
  const AdminAuthState.signedOut({AuthFailureKind? failure})
    : this._(isChecking: false, failure: failure);
  const AdminAuthState.authorized(AdminIdentity administrator)
    : this._(isChecking: false, administrator: administrator);

  final bool isChecking;
  final AdminIdentity? administrator;
  final AuthFailureKind? failure;
  bool get isAuthorized => administrator != null;
}

final authServiceProvider = Provider<AuthService>((ref) {
  final config = ref.watch(appConfigProvider);
  final service = config.repositoryMode == RepositoryMode.mock
      ? MockAuthService(autoLogin: config.mockAutoLogin)
      : SupabaseAuthService(ref.watch(supabaseClientProvider));
  ref.onDispose(service.dispose);
  return service;
});

final adminAuthProvider =
    StateNotifierProvider<AdminAuthController, AdminAuthState>((ref) {
      return AdminAuthController(ref.watch(authServiceProvider));
    });

class AdminAuthController extends StateNotifier<AdminAuthState> {
  AdminAuthController(this._service) : super(const AdminAuthState.checking()) {
    _subscription = _service.authChanges.listen(
      (_) => restoreSession(),
      onError: (_, _) => state = const AdminAuthState.signedOut(
        failure: AuthFailureKind.network,
      ),
    );
    restoreSession();
  }

  final AuthService _service;
  late final StreamSubscription<void> _subscription;
  int _operation = 0;

  Future<void> restoreSession() async {
    final operation = ++_operation;
    if (_service.currentUserId == null) {
      state = const AdminAuthState.signedOut();
      return;
    }
    state = const AdminAuthState.checking();
    try {
      final administrator = await _service.loadActiveAdministrator();
      if (operation != _operation) return;
      if (administrator == null) {
        await _service.signOut();
        state = const AdminAuthState.signedOut(
          failure: AuthFailureKind.administratorRequired,
        );
      } else {
        state = AdminAuthState.authorized(administrator);
      }
    } catch (_) {
      if (operation == _operation) {
        state = const AdminAuthState.signedOut(
          failure: AuthFailureKind.network,
        );
      }
    }
  }

  Future<void> signIn(String email, String password) async {
    final operation = ++_operation;
    state = const AdminAuthState.checking();
    try {
      await _service.signIn(email.trim(), password);
      final administrator = await _service.loadActiveAdministrator();
      if (operation != _operation) return;
      if (administrator == null) {
        await _service.signOut();
        state = const AdminAuthState.signedOut(
          failure: AuthFailureKind.administratorRequired,
        );
      } else {
        state = AdminAuthState.authorized(administrator);
      }
    } on AuthException catch (error) {
      if (operation != _operation) return;
      final invalid =
          error.code == 'invalid_credentials' ||
          error.message.toLowerCase().contains('invalid login');
      state = AdminAuthState.signedOut(
        failure: invalid
            ? AuthFailureKind.invalidCredentials
            : AuthFailureKind.unknown,
      );
    } catch (_) {
      if (operation == _operation) {
        state = const AdminAuthState.signedOut(
          failure: AuthFailureKind.network,
        );
      }
    }
  }

  Future<void> signOut() async {
    ++_operation;
    state = const AdminAuthState.checking();
    try {
      await _service.signOut();
    } finally {
      state = const AdminAuthState.signedOut();
    }
  }

  void clearFailure() {
    if (!state.isChecking && !state.isAuthorized) {
      state = const AdminAuthState.signedOut();
    }
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
