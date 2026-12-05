/// Stores the Supabase session tokens. The API client stays pure Dart; the
/// mobile app supplies a platform-backed implementation.
abstract class TokenStore {
  Future<String?> readAccessToken();
  Future<String?> readRefreshToken();
  Future<void> write({required String accessToken, String? refreshToken});
  Future<void> clear();
}

/// Test double and default for non-persistent contexts.
class InMemoryTokenStore implements TokenStore {
  InMemoryTokenStore({String? accessToken, String? refreshToken})
    : _access = accessToken,
      _refresh = refreshToken;

  String? _access;
  String? _refresh;

  @override
  Future<String?> readAccessToken() async => _access;

  @override
  Future<String?> readRefreshToken() async => _refresh;

  @override
  Future<void> write({
    required String accessToken,
    String? refreshToken,
  }) async {
    _access = accessToken;
    _refresh = refreshToken ?? _refresh;
  }

  @override
  Future<void> clear() async {
    _access = null;
    _refresh = null;
  }
}
