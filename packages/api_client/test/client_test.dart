import 'dart:convert';

import 'package:daily_gallery_api_client/daily_gallery_api_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

Map<String, Object?> _photoJson(String id) => {
  'id': id,
  'space_id': 'space-1',
  'author': {'id': 'user-1', 'display_name': 'Alice'},
  'mode': 'manual',
  'published_at': '2026-10-29T08:00:00Z',
  'expires_at': '2026-11-05T08:00:00Z',
  'width': 1200,
  'height': 1600,
  'version': 1,
  'media_path': '$id/media.jpg',
  'thumbnail_path': '$id/thumb.jpg',
  'location': null,
};

void main() {
  test('bootstrap reads the current account profile', () async {
    late http.Request seen;
    final client = DailyGalleryClient(
      baseUrl: Uri.parse('https://api.example.test'),
      tokenStore: InMemoryTokenStore(accessToken: 'token-1'),
      httpClient: MockClient((request) async {
        seen = request;
        return http.Response(
          jsonEncode({
            'user': {
              'id': 'user-1',
              'display_name': 'Alice',
              'email': 'alice@example.com',
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final user = await client.bootstrap();

    expect(seen.url.path, '/v1/me/bootstrap');
    expect(seen.headers['authorization'], 'Bearer token-1');
    expect(user.displayName, 'Alice');
    expect(user.email, 'alice@example.com');
  });

  test('timeline parses items and sends the bearer token', () async {
    late http.Request seen;
    final client = DailyGalleryClient(
      baseUrl: Uri.parse('https://api.example.test'),
      tokenStore: InMemoryTokenStore(accessToken: 'token-1'),
      httpClient: MockClient((request) async {
        seen = request;
        return http.Response(
          jsonEncode({
            'items': [_photoJson('photo-1')],
            'next_cursor': null,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final page = await client.timeline('space-1', limit: 10);

    expect(seen.url.path, '/v1/spaces/space-1/photos');
    expect(seen.url.queryParameters['limit'], '10');
    expect(seen.headers['authorization'], 'Bearer token-1');
    expect(page.items.single.author.displayName, 'Alice');
    expect(page.nextCursor, isNull);
  });

  test(
    'a 401 invokes onUnauthorized and surfaces an unauthorized ApiException',
    () async {
      var expired = 0;
      final client = DailyGalleryClient(
        baseUrl: Uri.parse('https://api.example.test'),
        tokenStore: InMemoryTokenStore(accessToken: 'stale'),
        onUnauthorized: () async => expired++,
        httpClient: MockClient((request) async {
          return http.Response(
            jsonEncode({
              'error': {'code': 'UNAUTHORIZED', 'message': 'expired'},
            }),
            401,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      await expectLater(
        client.spaces(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.isUnauthorized,
            'isUnauthorized',
            isTrue,
          ),
        ),
      );
      expect(expired, 1);
    },
  );

  test('beginAttempt sends an idempotency key and parses the ticket', () async {
    late http.Request seen;
    final client = DailyGalleryClient(
      baseUrl: Uri.parse('https://api.example.test'),
      tokenStore: InMemoryTokenStore(accessToken: 'token-1'),
      httpClient: MockClient((request) async {
        seen = request;
        return http.Response(
          jsonEncode({
            'attempt_id': 'attempt-9',
            'upload_url': 'https://api.example.test/v1/spaces/space-1/attempts/attempt-9/content',
            'expires_at': '2026-10-29T09:00:00Z',
            'replayed': false,
          }),
          201,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final ticket = await client.beginAttempt(
      'space-1',
      idempotencyKey: 'key-123',
      mode: 'manual',
      settingsRevision: 3,
      sourceFingerprint: 'asset-1',
      sourceContentDigest: 'a' * 64,
    );

    expect(seen.headers['idempotency-key'], 'key-123');
    expect(jsonDecode(seen.body), containsPair('settings_revision', 3));
    expect(ticket.attemptId, 'attempt-9');
    expect(ticket.replayed, isFalse);
  });

  test('transport failures surface as NetworkException', () async {
    final client = DailyGalleryClient(
      baseUrl: Uri.parse('https://api.example.test'),
      tokenStore: InMemoryTokenStore(accessToken: 'token-1'),
      httpClient: MockClient(
        (request) async => throw http.ClientException('offline'),
      ),
    );

    await expectLater(client.spaces(), throwsA(isA<NetworkException>()));
  });
}
