import 'package:crypto/crypto.dart';
import 'package:daily_gallery_api_client/daily_gallery_api_client.dart';
import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:photo_manager/photo_manager.dart';

import 'publish_flow.dart';

/// Picks one random readable photo that is not the last published file and
/// runs the normal publish flow. Runs only when automatic sharing is due.
class AutoShare {
  const AutoShare(this.api);

  final DailyGalleryClient api;

  /// Returns the published photo, or null when there is nothing to do.
  Future<Photo?> shareIfDue(Space space) async {
    final sharing = await api.sharing(space.id);
    if (sharing.mode != 'automatic' || !sharing.canShare) return null;
    final permission = await PhotoManager.requestPermissionExtend();
    if (!permission.isAuth) return null;
    final albums = await PhotoManager.getAssetPathList(
      type: RequestType.image,
      onlyAll: true,
    );
    if (albums.isEmpty) return null;
    final recent = await albums.first.getAssetListRange(start: 0, end: 60);
    if (recent.isEmpty) return null;
    final candidates = [...recent]..shuffle();
    for (final asset in candidates.take(8)) {
      final bytes = await asset.originBytes;
      if (bytes == null || bytes.length > 20 * 1024 * 1024) continue;
      final digest = sha256.convert(bytes).toString();
      if (digest == sharing.lastContentDigest) continue;
      try {
        return await publishAsset(
          api,
          spaceId: space.id,
          sharing: sharing,
          asset: asset,
          bytes: bytes,
          attachLocation: sharing.autoLocation,
        );
      } on ApiException catch (error) {
        if (error.code == 'NEXT_SHARE_NOT_READY') return null;
        if (error.code == 'SETTINGS_CHANGED' || error.code == 'SHARING_PAUSED')
          return null;
        rethrow;
      }
    }
    return null;
  }
}
