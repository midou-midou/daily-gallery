import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:photo_manager/photo_manager.dart';

const _storage = FlutterSecureStorage();

const photoReadPermission = PermissionRequestOption(
  androidPermission: AndroidPermission(
    type: RequestType.image,
    mediaLocation: false,
  ),
);

String _key(String userId, String spaceId) => 'dg.albums.$userId.$spaceId';

Future<Set<String>> loadAlbumSources(String userId, String spaceId) async {
  final raw = await _storage.read(key: _key(userId, spaceId));
  if (raw == null) return {};
  return (jsonDecode(raw) as List<dynamic>).cast<String>().toSet();
}

Future<void> saveAlbumSources(String userId, String spaceId, Set<String> ids) =>
    _storage.write(key: _key(userId, spaceId), value: jsonEncode(ids.toList()));
