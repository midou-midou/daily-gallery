import 'package:meta/meta.dart';

T _enumByName<T extends Enum>(List<T> values, Object? raw, String field) {
  for (final value in values) {
    if (value.name == raw) return value;
  }
  throw FormatException('Unknown $field: $raw');
}

DateTime _dateTime(Object? raw, String field) {
  if (raw is! String) throw FormatException('$field must be an RFC3339 string');
  return DateTime.parse(raw).toUtc();
}

DateTime? _optionalDateTime(Object? raw, String field) =>
    raw == null ? null : _dateTime(raw, field);

String _string(Object? raw, String field) {
  if (raw is! String) throw FormatException('$field must be a string');
  return raw;
}

int _int(Object? raw, String field) {
  if (raw is! int) throw FormatException('$field must be an integer');
  return raw;
}

bool _bool(Object? raw, String field) {
  if (raw is! bool) throw FormatException('$field must be a boolean');
  return raw;
}

Map<String, dynamic> _object(Object? raw, String field) {
  if (raw is! Map<String, dynamic>)
    throw FormatException('$field must be an object');
  return raw;
}

enum MembershipRole {
  owner,
  member;

  static MembershipRole fromJson(Object? raw) =>
      _enumByName(values, raw, 'role');
}

enum MembershipStatus {
  active,
  left;

  static MembershipStatus fromJson(Object? raw) =>
      _enumByName(values, raw, 'status');
}

enum ShareMode {
  manual,
  automatic;

  static ShareMode fromJson(Object? raw) => _enumByName(values, raw, 'mode');
}

enum PhotoLocationSource {
  capture,
  manual;

  static PhotoLocationSource fromJson(Object? raw) =>
      _enumByName(values, raw, 'location_source');
}

enum AttemptStatus {
  created,
  uploaded,
  published,
  cancelled,
  failed,
  expired;

  static AttemptStatus fromJson(Object? raw) =>
      _enumByName(values, raw, 'status');
}

@immutable
class User {
  const User({required this.id, required this.displayName, this.email = ''});

  factory User.fromJson(Map<String, dynamic> json) => User(
    id: _string(json['id'], 'id'),
    displayName: _string(json['display_name'], 'display_name'),
    email: json['email'] is String ? json['email'] as String : '',
  );

  final String id;
  final String displayName;
  final String email;

  Map<String, dynamic> toJson() => {
    'id': id,
    'display_name': displayName,
    if (email.isNotEmpty) 'email': email,
  };
}

@immutable
class Space {
  const Space({
    required this.id,
    required this.name,
    required this.ownerId,
    required this.createdAt,
  });

  factory Space.fromJson(Map<String, dynamic> json) => Space(
    id: _string(json['id'], 'id'),
    name: _string(json['name'], 'name'),
    ownerId: _string(json['owner_id'], 'owner_id'),
    createdAt: _dateTime(json['created_at'], 'created_at'),
  );

  final String id;
  final String name;
  final String ownerId;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'owner_id': ownerId,
    'created_at': createdAt.toIso8601String(),
  };
}

@immutable
class Membership {
  const Membership({
    required this.spaceId,
    required this.userId,
    required this.role,
    required this.status,
    required this.joinedAt,
    this.leftAt,
  });

  factory Membership.fromJson(Map<String, dynamic> json) => Membership(
    spaceId: _string(json['space_id'], 'space_id'),
    userId: _string(json['user_id'], 'user_id'),
    role: MembershipRole.fromJson(json['role']),
    status: MembershipStatus.fromJson(json['status']),
    joinedAt: _dateTime(json['joined_at'], 'joined_at'),
    leftAt: _optionalDateTime(json['left_at'], 'left_at'),
  );

  final String spaceId;
  final String userId;
  final MembershipRole role;
  final MembershipStatus status;
  final DateTime joinedAt;
  final DateTime? leftAt;

  bool get isActive => status == MembershipStatus.active;

  Map<String, dynamic> toJson() => {
    'space_id': spaceId,
    'user_id': userId,
    'role': role.name,
    'status': status.name,
    'joined_at': joinedAt.toIso8601String(),
    'left_at': leftAt?.toIso8601String(),
  };
}

@immutable
class MemberShareState {
  const MemberShareState({
    required this.spaceId,
    required this.userId,
    required this.mode,
    required this.paused,
    required this.autoLocation,
    required this.revision,
    this.lastPublishedAt,
    this.lastSourceFingerprint,
    this.lastContentDigest,
    this.lastError,
  });

  factory MemberShareState.fromJson(Map<String, dynamic> json) =>
      MemberShareState(
        spaceId: _string(json['space_id'], 'space_id'),
        userId: _string(json['user_id'], 'user_id'),
        mode: ShareMode.fromJson(json['mode']),
        paused: _bool(json['paused'], 'paused'),
        autoLocation: _bool(json['auto_location'], 'auto_location'),
        revision: _int(json['revision'], 'revision'),
        lastPublishedAt: _optionalDateTime(
          json['last_published_at'],
          'last_published_at',
        ),
        lastSourceFingerprint: json['last_source_fingerprint'] as String?,
        lastContentDigest: json['last_content_digest'] as String?,
        lastError: json['last_error'] as String?,
      );

  final String spaceId;
  final String userId;
  final ShareMode mode;
  final bool paused;
  final bool autoLocation;
  final int revision;
  final DateTime? lastPublishedAt;
  final String? lastSourceFingerprint;
  final String? lastContentDigest;
  final String? lastError;

  Map<String, dynamic> toJson() => {
    'space_id': spaceId,
    'user_id': userId,
    'mode': mode.name,
    'paused': paused,
    'auto_location': autoLocation,
    'revision': revision,
    'last_published_at': lastPublishedAt?.toIso8601String(),
    'last_source_fingerprint': lastSourceFingerprint,
    'last_content_digest': lastContentDigest,
    'last_error': lastError,
  };
}

@immutable
class PhotoAuthor {
  const PhotoAuthor({required this.id, required this.displayName});

  factory PhotoAuthor.fromJson(Map<String, dynamic> json) => PhotoAuthor(
    id: _string(json['id'], 'id'),
    displayName: _string(json['display_name'], 'display_name'),
  );

  final String id;
  final String displayName;

  Map<String, dynamic> toJson() => {'id': id, 'display_name': displayName};
}

@immutable
class PhotoLocation {
  const PhotoLocation({
    required this.latitude,
    required this.longitude,
    required this.source,
  });

  factory PhotoLocation.fromJson(Map<String, dynamic> json) => PhotoLocation(
    latitude: (json['lat'] as num).toDouble(),
    longitude: (json['lng'] as num).toDouble(),
    source: PhotoLocationSource.fromJson(json['source']),
  );

  final double latitude;
  final double longitude;
  final PhotoLocationSource source;

  Map<String, dynamic> toJson() => {
    'lat': latitude,
    'lng': longitude,
    'source': source.name,
  };
}

@immutable
class Photo {
  const Photo({
    required this.id,
    required this.spaceId,
    required this.author,
    required this.mode,
    required this.publishedAt,
    required this.expiresAt,
    required this.width,
    required this.height,
    required this.version,
    required this.mediaPath,
    required this.thumbnailPath,
    this.location,
  });

  factory Photo.fromJson(Map<String, dynamic> json) => Photo(
    id: _string(json['id'], 'id'),
    spaceId: _string(json['space_id'], 'space_id'),
    author: PhotoAuthor.fromJson(_object(json['author'], 'author')),
    mode: ShareMode.fromJson(json['mode']),
    publishedAt: _dateTime(json['published_at'], 'published_at'),
    expiresAt: _dateTime(json['expires_at'], 'expires_at'),
    width: _int(json['width'], 'width'),
    height: _int(json['height'], 'height'),
    version: _int(json['version'], 'version'),
    mediaPath: _string(json['media_path'], 'media_path'),
    thumbnailPath: _string(json['thumbnail_path'], 'thumbnail_path'),
    location: json['location'] == null
        ? null
        : PhotoLocation.fromJson(_object(json['location'], 'location')),
  );

  final String id;
  final String spaceId;
  final PhotoAuthor author;
  final ShareMode mode;
  final DateTime publishedAt;
  final DateTime expiresAt;
  final int width;
  final int height;
  final int version;
  final String mediaPath;
  final String thumbnailPath;
  final PhotoLocation? location;

  Map<String, dynamic> toJson() => {
    'id': id,
    'space_id': spaceId,
    'author': author.toJson(),
    'mode': mode.name,
    'published_at': publishedAt.toIso8601String(),
    'expires_at': expiresAt.toIso8601String(),
    'width': width,
    'height': height,
    'version': version,
    'media_path': mediaPath,
    'thumbnail_path': thumbnailPath,
    'location': location?.toJson(),
  };
}

@immutable
class ShareAttempt {
  const ShareAttempt({
    required this.id,
    required this.userId,
    required this.spaceId,
    required this.idempotencyKey,
    required this.settingsRevision,
    required this.sourceMode,
    required this.sourceContentDigest,
    required this.status,
    required this.createdAt,
    required this.expiresAt,
    this.objectKey,
    this.expectedChecksum,
    this.resultPhotoId,
  });

  factory ShareAttempt.fromJson(Map<String, dynamic> json) => ShareAttempt(
    id: _string(json['id'], 'id'),
    userId: _string(json['user_id'], 'user_id'),
    spaceId: _string(json['space_id'], 'space_id'),
    idempotencyKey: _string(json['idempotency_key'], 'idempotency_key'),
    settingsRevision: _int(json['settings_revision'], 'settings_revision'),
    sourceMode: ShareMode.fromJson(json['source_mode']),
    sourceContentDigest: _string(
      json['source_content_digest'],
      'source_content_digest',
    ),
    status: AttemptStatus.fromJson(json['status']),
    createdAt: _dateTime(json['created_at'], 'created_at'),
    expiresAt: _dateTime(json['expires_at'], 'expires_at'),
    objectKey: json['object_key'] as String?,
    expectedChecksum: json['expected_checksum'] as String?,
    resultPhotoId: json['result_photo_id'] as String?,
  );

  final String id;
  final String userId;
  final String spaceId;
  final String idempotencyKey;
  final int settingsRevision;
  final ShareMode sourceMode;
  final String sourceContentDigest;
  final AttemptStatus status;
  final DateTime createdAt;
  final DateTime expiresAt;
  final String? objectKey;
  final String? expectedChecksum;
  final String? resultPhotoId;

  Map<String, dynamic> toJson() => {
    'id': id,
    'user_id': userId,
    'space_id': spaceId,
    'idempotency_key': idempotencyKey,
    'settings_revision': settingsRevision,
    'source_mode': sourceMode.name,
    'source_content_digest': sourceContentDigest,
    'status': status.name,
    'created_at': createdAt.toIso8601String(),
    'expires_at': expiresAt.toIso8601String(),
    'object_key': objectKey,
    'expected_checksum': expectedChecksum,
    'result_photo_id': resultPhotoId,
  };
}

@immutable
class Invitation {
  const Invitation({
    required this.spaceId,
    required this.generation,
    required this.tokenHash,
    required this.codeHash,
    required this.createdAt,
    this.token,
    this.code,
    this.revokedAt,
  });

  factory Invitation.fromJson(Map<String, dynamic> json) => Invitation(
    spaceId: _string(json['space_id'], 'space_id'),
    generation: _int(json['generation'], 'generation'),
    tokenHash: _string(json['token_hash'], 'token_hash'),
    codeHash: _string(json['code_hash'], 'code_hash'),
    createdAt: _dateTime(json['created_at'], 'created_at'),
    token: json['token'] as String?,
    code: json['code'] as String?,
    revokedAt: _optionalDateTime(json['revoked_at'], 'revoked_at'),
  );

  final String spaceId;
  final int generation;
  final String tokenHash;
  final String codeHash;
  final DateTime createdAt;
  final String? token;
  final String? code;
  final DateTime? revokedAt;

  Map<String, dynamic> toJson() => {
    'space_id': spaceId,
    'generation': generation,
    'token_hash': tokenHash,
    'code_hash': codeHash,
    'created_at': createdAt.toIso8601String(),
    'token': token,
    'code': code,
    'revoked_at': revokedAt?.toIso8601String(),
  };
}
