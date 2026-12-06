import 'package:daily_gallery_mobile/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('inviteTokenFromUri', () {
    test('accepts daily gallery join links', () {
      expect(
        inviteTokenFromUri(
          Uri.parse('https://dailygallery.app/join/audit2345'),
        ),
        'audit2345',
      );
      expect(
        inviteTokenFromUri(Uri.parse('https://dailygallery.app/join/DG_7k-9')),
        'DG_7k-9',
      );
    });

    test('rejects unrelated, insecure and malformed links', () {
      expect(
        inviteTokenFromUri(Uri.parse('http://dailygallery.app/join/abc')),
        isNull,
      );
      expect(
        inviteTokenFromUri(Uri.parse('https://example.com/join/abc')),
        isNull,
      );
      expect(
        inviteTokenFromUri(Uri.parse('https://dailygallery.app/spaces/abc')),
        isNull,
      );
      expect(
        inviteTokenFromUri(
          Uri.parse('https://dailygallery.app/join/abc/extra'),
        ),
        isNull,
      );
      expect(
        inviteTokenFromUri(Uri.parse('https://dailygallery.app/join/a b')),
        isNull,
      );
    });
  });
}
