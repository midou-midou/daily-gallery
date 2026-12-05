import 'dart:convert';

import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:test/test.dart';

void main() {
  test('known SHA-256 vector for abc', () {
    expect(
      sourceContentDigestOfBytes(utf8.encode('abc')),
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    );
  });

  test(
    'streamed digest matches single buffer across chunk boundaries',
    () async {
      final bytes = List<int>.generate(4096, (i) => i % 251);
      final stream = Stream<List<int>>.fromIterable([
        bytes.sublist(0, 1),
        bytes.sublist(1, 1000),
        bytes.sublist(1000),
      ]);
      expect(
        await sourceContentDigest(stream),
        sourceContentDigestOfBytes(bytes),
      );
    },
  );

  test('digest format guard', () {
    final digest = sourceContentDigestOfBytes([1, 2, 3]);
    expect(isSourceContentDigest(digest), isTrue);
    expect(isSourceContentDigest(digest.toUpperCase()), isFalse);
    expect(isSourceContentDigest('abc'), isFalse);
  });
}
