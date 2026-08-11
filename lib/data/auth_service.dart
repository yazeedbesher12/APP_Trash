import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

class AdminIdentity {
  const AdminIdentity({
    required this.id,
    required this.email,
    required this.fullName,
  });
  final String id;
  final String email;
  final String fullName;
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
    _identity = AdminIdentity(
      id: 'mock-admin',
      email: email,
      fullName: 'WISBIN Administrator',
    );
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
        .select('id, full_name, role, account_status')
        .eq('id', user.id)
        .eq('role', 'administrator')
        .eq('account_status', 'active')
        .maybeSingle();
    if (row == null) return null;
    return AdminIdentity(
      id: row['id'] as String,
      email: user.email ?? '',
      fullName: row['full_name'] as String,
    );
  }

  @override
  Future<void> signOut() => _client.auth.signOut();

  @override
  Future<void> dispose() async {
    await _subscription.cancel();
    await _changes.close();
  }
}
