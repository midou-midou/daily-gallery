import 'package:daily_gallery_api_client/daily_gallery_api_client.dart';

import '../auth/auth_controller.dart';
import '../auth/secure_token_store.dart';
import '../config.dart';

/// Thin factory so screens depend on one construction point for the client.
class GalleryApi {
  GalleryApi._(this.client);

  final DailyGalleryClient client;

  factory GalleryApi.create(AuthController auth) {
    return GalleryApi._(
      DailyGalleryClient(
        baseUrl: AppConfig.apiBase,
        tokenStore: SecureTokenStore(),
        onUnauthorized: auth.signOut,
      ),
    );
  }
}
