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
  final latitude = asset.latitude;
  final longitude = asset.longitude;
  final hasLocation = attachLocation && (latitude != 0 || longitude != 0);
  return api.completeAttempt(
    spaceId,
    ticket.attemptId,
    expectedRevision: sharing.revision,
    latitude: hasLocation ? latitude : null,
    longitude: hasLocation ? longitude : null,
    source: hasLocation ? 'exif' : null,
  );
}

class MediaTooLargeException implements Exception {
  const MediaTooLargeException();

  @override
  String toString() => 'That photo is larger than 20 MB. Choose a smaller one.';
}
