import 'dart:convert';

import 'package:http/http.dart' as http;

/// Stable machine-readable API failure.
class ApiException implements Exception {
  ApiException({
    required this.statusCode,
    required this.code,
    required this.message,
    this.details,
    this.requestId,
    this.serverNow,
  });

  final int statusCode;
  final String code;
  final String message;
  final Map<String, Object?>? details;
  final String? requestId;
  final DateTime? serverNow;

  bool get isUnauthorized => statusCode == 401;
  bool get isConflict => statusCode == 409;

  factory ApiException.fromResponse(http.Response response) {
    Map<String, Object?>? body;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, Object?>) body = decoded;
    } catch (_) {
      body = null;
    }
    final error = body?['error'];
    final errorMap = error is Map<String, Object?>
        ? error
        : const <String, Object?>{};
    return ApiException(
      statusCode: response.statusCode,
      code: errorMap['code'] as String? ?? 'HTTP_${response.statusCode}',
      message: errorMap['message'] as String? ?? 'Request failed',
      details: errorMap['details'] as Map<String, Object?>?,
      requestId: body?['request_id'] as String?,
      serverNow: _parseDate(body?['server_now']),
    );
  }

  static DateTime? _parseDate(Object? value) =>
      value is String ? DateTime.tryParse(value)?.toUtc() : null;

  @override
  String toString() => 'ApiException($statusCode $code: $message)';
}

class NetworkException implements Exception {
  NetworkException(this.cause);
  final Object cause;

  @override
  String toString() => 'NetworkException: $cause';
}

class AuthExpiredException implements Exception {}
