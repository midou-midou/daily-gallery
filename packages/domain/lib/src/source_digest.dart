import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Version prefix of the source content digest contract.
const String sourceDigestVersion = 'source-sha256-v1';

final RegExp _digestPattern = RegExp(r'^[0-9a-f]{64}$');

bool isSourceContentDigest(String value) => _digestPattern.hasMatch(value);

/// Streams [bytes] through SHA-256 without buffering the whole file.
Future<String> sourceContentDigest(Stream<List<int>> bytes) async {
  final sink = _DigestSink();
  final input = sha256.startChunkedConversion(sink);
  await for (final chunk in bytes) {
    input.add(chunk);
  }
  input.close();
  final digest = sink.value;
  if (digest == null) {
    throw StateError('SHA-256 digest was not produced');
  }
  return digest.toString();
}

String sourceContentDigestOfBytes(List<int> bytes) =>
    sha256.convert(bytes).toString();

/// Encodes bytes as lowercase hex; useful for checksums in request payloads.
String hexOf(List<int> bytes) => base64.encode(bytes);

class _DigestSink implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) {
    value = data;
  }

  @override
  void close() {}
}
