import 'dart:io';

import 'package:daily_gallery_api_client/daily_gallery_api_client.dart';
import 'package:test/test.dart';

/// Contract smoke test against a real local API process.
///
/// Run with:
///   LIVE_API_BASE_URL=http://127.0.0.1:8080 dart test packages/api_client
void main() {
  final baseUrl = Platform.environment['LIVE_API_BASE_URL'];
  test('bootstrap connects to the live Go API without errors', () async {
    final client = DailyGalleryClient(
      baseUrl: Uri.parse(baseUrl!),
      tokenStore: InMemoryTokenStore(accessToken: 'dev-alice'),
    );
    addTearDown(client.close);

    final user = await client.bootstrap();

    expect(user.displayName, 'Alice');
    expect(user.email, 'alice@example.com');
  }, skip: baseUrl == null ? 'LIVE_API_BASE_URL is not set' : false);
}
