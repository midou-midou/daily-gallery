import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import 'secure_token_store.dart';

/// Result of a registration attempt. The UI must not claim "ready to login"
/// when the auth server actually created an unconfirmed email account.
enum RegistrationOutcome {
  readyToLogin,
  emailConfirmationRequired,
  alreadyRegistered,
}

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

  Future<RegistrationOutcome> register({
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
        return RegistrationOutcome.readyToLogin;
      }
      final result = await registration.auth.signUp(
        email: email,
        password: password,
        data: {'display_name': displayName},
      );
      final user = result.user;
      if (user == null) {
        return RegistrationOutcome.emailConfirmationRequired;
      }
      if (user.identities?.isEmpty == true) {
        return RegistrationOutcome.alreadyRegistered;
      }
      if (result.session != null) {
        return RegistrationOutcome.readyToLogin;
      }
      // Some Supabase deployments do not return a session from signUp even
      // though sign-in works. Verify the credential once so the UI never tells
      // the user "ready to login" unless that is actually true.
      try {
        final signedIn = await registration.auth.signInWithPassword(
          email: email,
          password: password,
        );
        return signedIn.session == null
            ? RegistrationOutcome.emailConfirmationRequired
            : RegistrationOutcome.readyToLogin;
      } on AuthException catch (error) {
        if (error.code == 'email_not_confirmed') {
          return RegistrationOutcome.emailConfirmationRequired;
        }
        rethrow;
      }
    } on AuthException catch (error) {
      if (!recoverProfile &&
          (error.code == 'user_already_exists' ||
              error.code == 'email_exists')) {
        return RegistrationOutcome.alreadyRegistered;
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
