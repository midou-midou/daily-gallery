import 'models.dart';

/// Consecutive window during which a member publishes at most one photo.
const Duration shareWindow = Duration(hours: 24);

/// How long a published photo stays visible.
const Duration photoRetention = Duration(hours: 168);

/// Maximum accepted upload size (20 MiB).
const int maxMediaBytes = 20 * 1024 * 1024;

/// Maximum accepted decoded pixel count (50 MP).
const int maxMediaPixels = 50 * 1000 * 1000;

/// Maximum accepted space name length.
const int maxSpaceNameLength = 80;

const Set<String> acceptedImageTypes = {
  'image/jpeg',
  'image/png',
  'image/webp',
  'image/heic',
};

/// Start of the next publish window, or `null` when nothing was published yet.
DateTime? nextShareAt(DateTime? lastPublishedAt) =>
    lastPublishedAt?.toUtc().add(shareWindow);

/// Whether the member may publish at [now].
bool isShareDue({DateTime? lastPublishedAt, required DateTime now}) {
  final last = lastPublishedAt?.toUtc();
  if (last == null) return true;
  return !now.toUtc().isBefore(last.add(shareWindow));
}

DateTime photoExpiresAt(DateTime publishedAt) =>
    publishedAt.toUtc().add(photoRetention);

bool isPhotoVisible({required DateTime expiresAt, required DateTime now}) =>
    now.toUtc().isBefore(expiresAt.toUtc());

enum MediaRejection { empty, tooLarge, tooManyPixels, unsupportedType }

/// Returns the first rejection reason, or `null` when the upload is acceptable.
MediaRejection? validateMedia({
  required int byteLength,
  required int width,
  required int height,
  required String contentType,
}) {
  if (byteLength <= 0) return MediaRejection.empty;
  if (byteLength > maxMediaBytes) return MediaRejection.tooLarge;
  if (width <= 0 || height <= 0 || width * height > maxMediaPixels) {
    return MediaRejection.tooManyPixels;
  }
  if (!acceptedImageTypes.contains(contentType.toLowerCase())) {
    return MediaRejection.unsupportedType;
  }
  return null;
}

enum LocationRejection {
  incompleteCoordinates,
  coordinatesWithoutSource,
  sourceWithoutCoordinates,
  latitudeOutOfRange,
  longitudeOutOfRange,
}

/// Validates the optional explicit location fields of a publish request.
LocationRejection? validatePhotoLocation({
  double? latitude,
  double? longitude,
  PhotoLocationSource? source,
}) {
  if (latitude == null || longitude == null) {
    if (latitude == null && longitude == null) {
      return source == null ? null : LocationRejection.sourceWithoutCoordinates;
    }
    return LocationRejection.incompleteCoordinates;
  }
  if (source == null) return LocationRejection.coordinatesWithoutSource;
  final lat = latitude;
  final lng = longitude;
  if (!lat.isFinite || lat < -90 || lat > 90) {
    return LocationRejection.latitudeOutOfRange;
  }
  if (!lng.isFinite || lng < -180 || lng > 180) {
    return LocationRejection.longitudeOutOfRange;
  }
  return null;
}

bool isValidSpaceName(String name) {
  final trimmed = name.trim();
  return trimmed.isNotEmpty && trimmed.length <= maxSpaceNameLength;
}

/// Uppercases an invite code and drops separators typed by the user.
String normalizeInviteCode(String input) =>
    input.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
