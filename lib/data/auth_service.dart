import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

class AdminIdentity {
  const AdminIdentity({required this.id, required this.email});
  final String id;
  final String email;
}

abstract interface class AuthService {
  String? get currentUserId;
  Stream<void> get authChanges;
  Future<void> signIn(String email, String password);
  Future<AdminIdentity?> loadActiveAdministrator();
  Future<void> signOut();
  Future<void> dispose();
}

class MockAuthService implements AuthService {
  MockAuthService({bool autoLogin = false})
    : _identity = autoLogin
          ? const AdminIdentity(id: 'mock-admin', email: 'admin@wisbin.local')
          : null;

  final _changes = StreamController<void>.broadcast();
  AdminIdentity? _identity;

  @override
  String? get currentUserId => _identity?.id;
  @override
  Stream<void> get authChanges => _changes.stream;

  @override
  Future<void> signIn(String email, String password) async {
    if (!email.contains('@') || password.isEmpty) {
      throw const AuthException('Invalid login credentials');
    }
    _identity = AdminIdentity(id: 'mock-admin', email: email);
    _changes.add(null);
  }

  @override
  Future<AdminIdentity?> loadActiveAdministrator() async => _identity;

  @override
  Future<void> signOut() async {
    _identity = null;
    _changes.add(null);
  }

  @override
  Future<void> dispose() => _changes.close();
}

class SupabaseAuthService implements AuthService {
  SupabaseAuthService(this._client) {
    _subscription = _client.auth.onAuthStateChange.listen(
      (_) => _changes.add(null),
      onError: (_, _) => _changes.add(null),
    );
  }

  final SupabaseClient _client;
  final _changes = StreamController<void>.broadcast();
  late final StreamSubscription<AuthState> _subscription;

  @override
  String? get currentUserId => _client.auth.currentUser?.id;
  @override
  Stream<void> get authChanges => _changes.stream;

  @override
  Future<void> signIn(String email, String password) async {
    await _client.auth.signInWithPassword(email: email, password: password);
  }

  @override
  Future<AdminIdentity?> loadActiveAdministrator() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    final row = await _client
        .from('profiles')
        .select('id, is_active')
        .eq('id', user.id)
        .eq('is_active', true)
        .maybeSingle();
    if (row == null) return null;
    return AdminIdentity(id: row['id'] as String, email: user.email ?? '');
  }

  @override
  Future<void> signOut() => _client.auth.signOut();

  @override
  Future<void> dispose() async {
    await _subscription.cancel();
    await _changes.close();
  }
}
