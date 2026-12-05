import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:test/test.dart';

void main() {
  group('share window', () {
    final last = DateTime.utc(2026, 1, 1, 8);

    test('first publish is always due', () {
      expect(isShareDue(now: last), isTrue);
      expect(nextShareAt(null), isNull);
    });

    test('is not due before 24 hours', () {
      expect(
        isShareDue(
          lastPublishedAt: last,
          now: last.add(const Duration(hours: 23, minutes: 59)),
        ),
        isFalse,
      );
    });

    test('is due exactly at 24 hours', () {
      expect(
        isShareDue(
          lastPublishedAt: last,
          now: last.add(const Duration(hours: 24)),
        ),
        isTrue,
      );
    });

    test('nextShareAt is last publish plus 24 hours', () {
      expect(nextShareAt(last), last.add(const Duration(hours: 24)));
    });
  });

  group('photo retention', () {
    final published = DateTime.utc(2026, 2, 1, 10);

    test('expires after 168 hours', () {
      expect(
        photoExpiresAt(published),
        published.add(const Duration(hours: 168)),
      );
    });

    test('visible strictly before expiry', () {
      final expires = photoExpiresAt(published);
      expect(
        isPhotoVisible(
          expiresAt: expires,
          now: expires.subtract(const Duration(seconds: 1)),
        ),
        isTrue,
      );
      expect(isPhotoVisible(expiresAt: expires, now: expires), isFalse);
      expect(
        isPhotoVisible(
          expiresAt: expires,
          now: expires.add(const Duration(seconds: 1)),
        ),
        isFalse,
      );
    });
  });

  group('media validation', () {
    test('accepts a normal jpeg', () {
      expect(
        validateMedia(
          byteLength: 1024,
          width: 100,
          height: 100,
          contentType: 'image/jpeg',
        ),
        isNull,
      );
    });

    test('rejects empty, oversized and unknown types', () {
      expect(
        validateMedia(
          byteLength: 0,
          width: 10,
          height: 10,
          contentType: 'image/jpeg',
        ),
        MediaRejection.empty,
      );
      expect(
        validateMedia(
          byteLength: maxMediaBytes + 1,
          width: 10,
          height: 10,
          contentType: 'image/jpeg',
        ),
        MediaRejection.tooLarge,
      );
      expect(
        validateMedia(
          byteLength: 10,
          width: 10,
          height: 10,
          contentType: 'image/gif',
        ),
        MediaRejection.unsupportedType,
      );
    });

    test('rejects more than 50 megapixels', () {
      expect(
        validateMedia(
          byteLength: 10,
          width: 8000,
          height: 7000,
          contentType: 'image/jpeg',
        ),
        MediaRejection.tooManyPixels,
      );
    });
  });

  group('photo location', () {
    test('accepts absent location', () {
      expect(validatePhotoLocation(), isNull);
    });

    test('accepts a valid explicit capture location', () {
      expect(
        validatePhotoLocation(
          latitude: 31.2,
          longitude: 121.5,
          source: PhotoLocationSource.capture,
        ),
        isNull,
      );
    });

    test('rejects partial coordinates', () {
      expect(
        validatePhotoLocation(
          latitude: 31.2,
          source: PhotoLocationSource.capture,
        ),
        LocationRejection.incompleteCoordinates,
      );
    });

    test(
      'rejects coordinates without source and source without coordinates',
      () {
        expect(
          validatePhotoLocation(latitude: 31.2, longitude: 121.5),
          LocationRejection.coordinatesWithoutSource,
        );
        expect(
          validatePhotoLocation(source: PhotoLocationSource.manual),
          LocationRejection.sourceWithoutCoordinates,
        );
      },
    );

    test('rejects out of range values', () {
      expect(
        validatePhotoLocation(
          latitude: 91,
          longitude: 0,
          source: PhotoLocationSource.capture,
        ),
        LocationRejection.latitudeOutOfRange,
      );
      expect(
        validatePhotoLocation(
          latitude: 0,
          longitude: -181,
          source: PhotoLocationSource.capture,
        ),
        LocationRejection.longitudeOutOfRange,
      );
    });
  });

  test('space name rules', () {
    expect(isValidSpaceName('  Weekend  '), isTrue);
    expect(isValidSpaceName('   '), isFalse);
    expect(isValidSpaceName('x' * (maxSpaceNameLength + 1)), isFalse);
  });

  test('invite code normalization', () {
    expect(normalizeInviteCode(' ab-12 cd '), 'AB12CD');
  });
}
