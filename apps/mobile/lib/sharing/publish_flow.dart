import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:daily_gallery_api_client/daily_gallery_api_client.dart';
import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:photo_manager/photo_manager.dart';

/// One publish attempt shared by manual picking and automatic sharing:
/// begin → upload → complete. The caller owns UI feedback.
Future<Photo> publishAsset(
  DailyGalleryClient api, {
  required String spaceId,
  required SharingState sharing,
  required AssetEntity asset,
  required Uint8List bytes,
  bool attachLocation = false,
  ({double latitude, double longitude, String source})? confirmedLocation,
}) async {
  if (bytes.length > 20 * 1024 * 1024) {
    throw const MediaTooLargeException();
  }
  final digest = sha256.convert(bytes).toString();
  final key =
      'm_${DateTime.now().microsecondsSinceEpoch}_${Random().nextInt(1 << 32)}';
  final ticket = await api.beginAttempt(
    spaceId,
    idempotencyKey: key,
    mode: sharing.mode,
    settingsRevision: sharing.revision,
    sourceFingerprint: asset.id,
    sourceContentDigest: digest,
  );
  await api.uploadContent(
    spaceId,
    ticket.attemptId,
    bytes,
    contentType: 'image/jpeg',
    checksum: digest,
  );
  final location =
      confirmedLocation ??
      (attachLocation ? await _captureLocation(asset) : null);
  return api.completeAttempt(
    spaceId,
    ticket.attemptId,
    expectedRevision: sharing.revision,
    latitude: location?.latitude,
    longitude: location?.longitude,
    source: location?.source,
  );
}

class MediaTooLargeException implements Exception {
  const MediaTooLargeException();

  @override
  String toString() => 'That photo is larger than 20 MB. Choose a smaller one.';
}

Future<({double latitude, double longitude, String source})?> _captureLocation(
  AssetEntity asset,
) async {
  try {
    final point = await asset.latlngAsync();
    if (point != null && (point.latitude != 0 || point.longitude != 0)) {
      return (
        latitude: point.latitude,
        longitude: point.longitude,
        source: 'exif',
      );
    }
  } on Exception {
    // Permission to read the photo can outlive access to its location metadata.
  }
  return null;
}
