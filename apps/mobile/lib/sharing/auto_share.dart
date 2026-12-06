import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:daily_gallery_api_client/daily_gallery_api_client.dart';
import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:photo_manager/photo_manager.dart';

import 'album_sources.dart';
import 'publish_flow.dart';

/// Picks one random readable photo that is not the last published file and
/// runs the normal publish flow. Runs only when automatic sharing is due.
class AutoShare {
  const AutoShare(this.api);

  final DailyGalleryClient api;

  /// Returns the published photo, or null when there is nothing to do.
  Future<Photo?> shareIfDue(Space space, {required String userId}) async {
    final sharing = await api.sharing(space.id);
    if (sharing.mode != 'automatic' || !sharing.canShare) return null;
    final selected = await loadAlbumSources(userId, space.id);
    if (selected.isEmpty) return null;
    final permission = await PhotoManager.getPermissionState(
      requestOption: photoReadPermission,
    );
    if (!permission.hasAccess) return null;
    final albums = await PhotoManager.getAssetPathList(type: RequestType.image);
    final uniqueAssets = <String, AssetEntity>{};
    for (final album in albums.where((album) => selected.contains(album.id))) {
      for (var page = 0; ; page++) {
        final assets = await album.getAssetListPaged(page: page, size: 150);
        for (final asset in assets) {
          uniqueAssets[asset.id] = asset;
        }
        if (assets.length < 150) break;
      }
    }
    final candidates = uniqueAssets.values.toList()..shuffle();
    ({AssetEntity asset, Uint8List bytes})? pick;
    for (final asset in candidates) {
      final bytes = await asset.originBytes;
      if (bytes == null || bytes.isEmpty || bytes.length > 20 * 1024 * 1024)
        continue;
      pick ??= (asset: asset, bytes: bytes);
      if (sha256.convert(bytes).toString() != sharing.lastContentDigest) {
        pick = (asset: asset, bytes: bytes);
        break;
      }
    }
    if (pick == null) return null;
    final current = await loadAlbumSources(userId, space.id);
    if (selected.length != current.length || !selected.containsAll(current))
      return null;
    try {
      return await publishAsset(
        api,
        spaceId: space.id,
        sharing: sharing,
        asset: pick.asset,
        bytes: pick.bytes,
        attachLocation: sharing.autoLocation,
      );
    } on ApiException catch (error) {
      if (const {
        'NEXT_SHARE_NOT_READY',
        'SETTINGS_CHANGED',
        'SHARING_PAUSED',
      }.contains(error.code)) {
        return null;
      }
      rethrow;
    }
  }
}
