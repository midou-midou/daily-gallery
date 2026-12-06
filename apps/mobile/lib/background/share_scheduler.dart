import 'package:daily_gallery_api_client/daily_gallery_api_client.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:workmanager/workmanager.dart';

import '../config.dart';
import '../sharing/auto_share.dart';

const _taskName = 'dg.auto-share';
const _uniqueName = 'dg.auto-share-hourly';

/// Reads the persisted session token without a platform channel round-trip
/// through Supabase, so the background isolate can act on its own.
class _BackgroundTokenStore implements TokenStore {
  _BackgroundTokenStore(this._access);

  final String _access;

  @override
  Future<String?> readAccessToken() async => _access;

  @override
  Future<String?> readRefreshToken() async => null;

  @override
  Future<void> write({
    required String accessToken,
    String? refreshToken,
  }) async {}

  @override
  Future<void> clear() async {}
}

@pragma('vm:entry-point')
void shareCallbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      const storage = FlutterSecureStorage();
      final access = await storage.read(key: 'dg.access_token');
      if (access == null || access.isEmpty) return true;
      final client = DailyGalleryClient(
        baseUrl: Uri.parse(AppConfig.apiBaseUrl),
        tokenStore: _BackgroundTokenStore(access),
      );
      try {
        final user = await client.bootstrap();
        final spaces = await client.spaces();
        for (final space in spaces) {
          await AutoShare(client).shareIfDue(space, userId: user.id);
        }
      } finally {
        client.close();
      }
    } catch (error, stack) {
      // Background failures are retried by the OS; never crash the worker.
      debugPrint('auto-share task failed: $error\n$stack');
    }
    return true;
  });
}

/// Registers the hourly automatic-sharing task. Safe to call on every launch;
/// the OS keeps a single pending unique task.
class ShareScheduler {
  static Future<void> initialize() async {
    if (kIsWeb) return;
    await Workmanager().initialize(shareCallbackDispatcher);
    await Workmanager().registerPeriodicTask(
      _uniqueName,
      _taskName,
      frequency: const Duration(hours: 1),
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );
  }
}
