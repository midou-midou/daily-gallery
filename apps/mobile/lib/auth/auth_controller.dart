import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import 'secure_token_store.dart';

/// Owns the Supabase session and mirrors its tokens into the secure store so the
/// pure-Dart API client can authenticate without importing Flutter.
class AuthController extends ChangeNotifier {
  AuthController(this._supabase, this._store) {
    _subscription = _supabase.auth.onAuthStateChange.listen((state) async {
      await _persist(state.session);
      if (_supabase.auth.currentSession != state.session) return;
      _session = state.session;
      notifyListeners();
    });
  }

  final SupabaseClient _supabase;
  final SecureTokenStore _store;
  StreamSubscription<AuthState>? _subscription;
  Session? _session;
  bool _initializing = true;

  Session? get session => _session;
  bool get initializing => _initializing;
  String? get userId => _session?.user.id;

  Future<void> restore() async {
    _session = _supabase.auth.currentSession;
    await _persist(_session);
    _initializing = false;
    notifyListeners();
  }

  Future<void> signInWithPassword({
    required String email,
    required String password,
  }) async {
    await _supabase.auth.signInWithPassword(email: email, password: password);
  }

  Future<bool> register({
    required String email,
    required String password,
    required String displayName,
    bool recoverProfile = false,
  }) async {
    final registration = SupabaseClient(
      AppConfig.supabaseUrl,
      AppConfig.supabaseAnonKey,
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
    );
    try {
      if (recoverProfile) {
        await registration.auth.signInWithPassword(
          email: email,
          password: password,
        );
        await registration.auth.updateUser(
          UserAttributes(data: {'display_name': displayName}),
        );
        return true;
      }
      final result = await registration.auth.signUp(
        email: email,
        password: password,
        data: {'display_name': displayName},
      );
      final user = result.user;
      return user == null ||
          user.identities?.isEmpty == true ||
          user.userMetadata?['display_name'] == displayName;
    } on AuthException catch (error) {
      if (!recoverProfile &&
          (error.code == 'user_already_exists' ||
              error.code == 'email_exists')) {
        return true;
      }
      rethrow;
    } finally {
      await registration.dispose();
    }
  }

  Future<void> sendOtp(String email) async {
    await _supabase.auth.signInWithOtp(email: email.trim());
  }

  Future<void> verifyOtp({required String email, required String code}) async {
    final response = await _supabase.auth.verifyOTP(
      type: OtpType.email,
      email: email.trim(),
      token: code.trim(),
    );
    _session = response.session;
    await _persist(_session);
    notifyListeners();
  }

  /// Local-first sign-out. The local session is invalidated first so a failed
  /// or offline remote revocation can never restore the old protected UI.
  Future<void> signOut() async {
    _session = null;
    notifyListeners();
    try {
      await _store.clear();
    } finally {
      try {
        await _supabase.auth.signOut();
      } catch (_) {
        // The local session is already gone; remote failure must not undo it.
      }
    }
  }

  Future<void> _persist(Session? session) async {
    if (session == null) return;
    await _store.write(
      accessToken: session.accessToken,
      refreshToken: session.refreshToken,
    );
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
