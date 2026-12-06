import 'dart:convert';
import 'dart:typed_data';

import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:http/http.dart' as http;

import 'exceptions.dart';
import 'token_store.dart';

class TimelinePage {
  TimelinePage({required this.items, required this.nextCursor});
  final List<Photo> items;
  final String? nextCursor;
}

class UploadTicket {
  UploadTicket({
    required this.attemptId,
    required this.uploadUrl,
    required this.expiresAt,
    required this.replayed,
  });
  final String attemptId;
  final String uploadUrl;
  final DateTime expiresAt;
  final bool replayed;
}

class SharingState {
  SharingState({
    required this.spaceId,
    required this.mode,
    required this.paused,
    required this.autoLocation,
    required this.revision,
    required this.lastPublishedAt,
    required this.nextShareAt,
    required this.latestPhotoId,
    required this.lastError,
    this.lastContentDigest,
  });

  final String spaceId;
  final String mode;
  final bool paused;
  final bool autoLocation;
  final int revision;
  final DateTime? lastPublishedAt;
  final DateTime? nextShareAt;
  final String? latestPhotoId;
  final String? lastError;
  final String? lastContentDigest;

  bool get canShare =>
      !paused &&
      (nextShareAt == null || !DateTime.now().toUtc().isBefore(nextShareAt!));

  factory SharingState.fromJson(Map<String, Object?> json) => SharingState(
    spaceId: json['space_id']! as String,
    mode: json['mode']! as String,
    paused: json['paused'] == true,
    autoLocation: json['auto_location'] == true,
    revision: json['revision']! as int,
    lastPublishedAt: _date(json['last_published_at']),
    nextShareAt: _date(json['next_share_at']),
    latestPhotoId: json['latest_photo_id'] as String?,
    lastError: json['last_error'] as String?,
    lastContentDigest: json['last_content_digest'] as String?,
  );

  static DateTime? _date(Object? value) =>
      value is String ? DateTime.tryParse(value)?.toUtc() : null;
}

class InviteView {
  InviteView({
    required this.code,
    required this.link,
    required this.generation,
  });
  final String code;
  final String link;
  final int generation;

  factory InviteView.fromJson(Map<String, Object?> json) => InviteView(
    code: json['code']! as String,
    link: json['link']! as String,
    generation: json['generation']! as int,
  );
}

/// Typed client for the Daily Gallery REST API. All methods throw
/// [ApiException] for contract errors and [NetworkException] for transport
/// failures; callers never parse JSON themselves.
class DailyGalleryClient {
  DailyGalleryClient({
    required this.baseUrl,
    required this.tokenStore,
    http.Client? httpClient,
    Future<void> Function()? onUnauthorized,
  }) : _http = httpClient ?? http.Client(),
       _onUnauthorized = onUnauthorized;

  final Uri baseUrl;
  final TokenStore tokenStore;
  final http.Client _http;
  final Future<void> Function()? _onUnauthorized;

  Uri _uri(String path, [Map<String, String>? query]) {
    final normalized = path.startsWith('/') ? path : '/$path';
    return baseUrl.replace(
      path: '${baseUrl.path.replaceAll(RegExp(r'/$'), '')}/v1$normalized',
      queryParameters: query,
    );
  }

  Future<Map<String, String>> _headers({String? idempotencyKey}) async {
    final token = await tokenStore.readAccessToken();
    if (token == null || token.isEmpty) throw AuthExpiredException();
    return {
      'authorization': 'Bearer $token',
      'accept': 'application/json',
      if (idempotencyKey != null) 'idempotency-key': idempotencyKey,
    };
  }

  Future<Map<String, Object?>> _json(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    String? idempotencyKey,
  }) async {
    final request = http.Request(method, _uri(path, query));
    request.headers.addAll(await _headers(idempotencyKey: idempotencyKey));
    if (body != null) {
      request.headers['content-type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    http.Response response;
    try {
      response = await http.Response.fromStream(await _http.send(request));
    } on Object catch (error) {
      throw NetworkException(error);
    }
    if (response.statusCode == 401) {
      await _onUnauthorized?.call();
      throw ApiException.fromResponse(response);
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException.fromResponse(response);
    }
    if (response.body.trim().isEmpty) return const {};
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, Object?>) {
      throw ApiException(
        statusCode: response.statusCode,
        code: 'MALFORMED_RESPONSE',
        message: 'Expected a JSON object',
      );
    }
    return decoded;
  }

  /// Current account profile. The response is bound to the bearer token and
  /// must never be persisted in a shared cache.
  Future<User> bootstrap() async {
    final json = await _json('GET', '/me/bootstrap');
    final user = json['user'];
    if (user is! Map<String, Object?>) {
      throw ApiException(
        statusCode: 200,
        code: 'MALFORMED_RESPONSE',
        message: 'bootstrap response did not contain a user',
      );
    }
    return User.fromJson(user);
  }

  Future<List<Space>> spaces() async {
    final json = await _json('GET', '/spaces');
    final items = json['items'] as List<Object?>? ?? const [];
    return items.cast<Map<String, Object?>>().map(Space.fromJson).toList();
  }

  Future<Space> createSpace(String name) async {
    final json = await _json('POST', '/spaces', body: {'name': name});
    return Space.fromJson({
      'id': json['id'],
      'name': json['name'],
      'owner_id': json['owner_id'] ?? '',
      'created_at': json['created_at'] ?? '',
    });
  }

  Future<List<Member>> members(String spaceId) async {
    final json = await _json('GET', '/spaces/$spaceId/members');
    final items = json['items'] as List<Object?>? ?? const [];
    return items.cast<Map<String, Object?>>().map(Member.fromJson).toList();
  }

  Future<void> leaveSpace(String spaceId) async {
    await _json('DELETE', '/spaces/$spaceId/membership');
  }

  Future<InviteView> invite(String spaceId) async {
    final json = await _json('GET', '/spaces/$spaceId/invite');
    return InviteView.fromJson(json);
  }

  Future<InviteView> resetInvite(String spaceId) async {
    final json = await _json('POST', '/spaces/$spaceId/invite/reset');
    return InviteView.fromJson(json);
  }

  Future<Space?> join({String? token, String? code}) async {
    final json = await _json(
      'POST',
      '/memberships/join',
      body: {if (token != null) 'token': token, if (code != null) 'code': code},
    );
    final space = json['space'];
    return space is Map<String, dynamic> ? Space.fromJson(space) : null;
  }

  Future<SharingState> sharing(String spaceId) async {
    final json = await _json('GET', '/spaces/$spaceId/sharing');
    return SharingState.fromJson(json);
  }

  Future<SharingState> patchSharing(
    String spaceId, {
    required int expectedRevision,
    bool? paused,
    bool? autoLocation,
    String? mode,
    bool sourcesChanged = false,
  }) async {
    final json = await _json(
      'PATCH',
      '/spaces/$spaceId/sharing',
      body: {
        'expected_revision': expectedRevision,
        if (sourcesChanged) 'sources_changed': true,
        if (paused != null) 'paused': paused,
        if (autoLocation != null) 'auto_location': autoLocation,
        if (mode != null) 'mode': mode,
      },
    );
    return SharingState.fromJson(json);
  }

  Future<TimelinePage> timeline(
    String spaceId, {
    String? cursor,
    int limit = 30,
  }) async {
    final json = await _json(
      'GET',
      '/spaces/$spaceId/photos',
      query: {'limit': '$limit', if (cursor != null) 'cursor': cursor},
    );
    return _page(json);
  }

  Future<TimelinePage> mapPhotos(
    String spaceId, {
    required String bbox,
    String? cursor,
    int limit = 100,
  }) async {
    final json = await _json(
      'GET',
      '/spaces/$spaceId/map-photos',
      query: {
        'bbox': bbox,
        'limit': '$limit',
        if (cursor != null) 'cursor': cursor,
      },
    );
    return _page(json);
  }

  TimelinePage _page(Map<String, Object?> json) {
    final items = (json['items'] as List<Object?>? ?? const [])
        .cast<Map<String, Object?>>()
        .map(Photo.fromJson)
        .toList();
    return TimelinePage(
      items: items,
      nextCursor: json['next_cursor'] as String?,
    );
  }

  Future<Photo> photo(String spaceId, String photoId) async {
    final json = await _json('GET', '/spaces/$spaceId/photos/$photoId');
    return Photo.fromJson(json);
  }

  Future<Uint8List> mediaBytes(
    String spaceId,
    String photoId, {
    bool thumbnail = false,
  }) async {
    final uri = _uri(
      '/spaces/$spaceId/photos/$photoId/media',
      thumbnail ? {'variant': 'thumbnail'} : null,
    );
    final response = await _http.get(uri, headers: await _headers());
    if (response.statusCode != 200) throw ApiException.fromResponse(response);
    return response.bodyBytes;
  }

  Future<Photo> patchLocation(
    String spaceId,
    String photoId, {
    required int expectedVersion,
    double? latitude,
    double? longitude,
    String? source,
  }) async {
    final json = await _json(
      'PATCH',
      '/spaces/$spaceId/photos/$photoId/location',
      body: {
        'expected_version': expectedVersion,
        'location': latitude == null
            ? null
            : {'lat': latitude, 'lng': longitude, 'source': source},
      },
    );
    return Photo.fromJson(json);
  }

  Future<UploadTicket> beginAttempt(
    String spaceId, {
    required String idempotencyKey,
    required String mode,
    required int settingsRevision,
    required String sourceFingerprint,
    required String sourceContentDigest,
  }) async {
    final json = await _json(
      'POST',
      '/spaces/$spaceId/attempts',
      idempotencyKey: idempotencyKey,
      body: {
        'mode': mode,
        'settings_revision': settingsRevision,
        'source_fingerprint': sourceFingerprint,
        'source_content_digest': sourceContentDigest,
      },
    );
    return UploadTicket(
      attemptId: json['attempt_id']! as String,
      uploadUrl: json['upload_url']! as String,
      expiresAt: DateTime.parse(json['expires_at']! as String).toUtc(),
      replayed: json['replayed'] == true,
    );
  }

  Future<void> uploadContent(
    String spaceId,
    String attemptId,
    Uint8List bytes, {
    required String contentType,
    String? checksum,
  }) async {
    final uri = _uri('/spaces/$spaceId/attempts/$attemptId/content');
    final response = await _http.put(
      uri,
      headers: {
        ...await _headers(),
        'content-type': contentType,
        if (checksum != null) 'x-content-sha256': checksum,
      },
      body: bytes,
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException.fromResponse(response);
    }
  }

  Future<Photo> completeAttempt(
    String spaceId,
    String attemptId, {
    required int expectedRevision,
    double? latitude,
    double? longitude,
    String? source,
  }) async {
    final json = await _json(
      'POST',
      '/spaces/$spaceId/attempts/$attemptId/complete',
      body: {
        'expected_revision': expectedRevision,
        'location': latitude == null
            ? null
            : {'lat': latitude, 'lng': longitude, 'source': source},
      },
    );
    return Photo.fromJson(json);
  }

  Future<void> cancelAttempt(String spaceId, String attemptId) async {
    await _json('DELETE', '/spaces/$spaceId/attempts/$attemptId');
  }

  void close() => _http.close();
}

class Member {
  Member({required this.id, required this.displayName, required this.role});
  final String id;
  final String displayName;
  final String role;

  factory Member.fromJson(Map<String, Object?> json) => Member(
    id: json['id']! as String,
    displayName: json['display_name']! as String,
    role: json['role']! as String,
  );
}
