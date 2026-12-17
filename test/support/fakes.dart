import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Adapter HTTP palsu: tanpa jaringan.
class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) => handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody jsonBody(Object body, int status, {Map<String, List<String>>? headers}) => ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
        ...?headers,
      },
    );

Map<String, dynamic> tokensJson(String access, String refresh) => {
      'access_token': access,
      'refresh_token': refresh,
      'access_expires_at': '2030-01-01T00:00:00Z',
      'refresh_expires_at': '2030-02-01T00:00:00Z',
    };

Map<String, dynamic> errorJson(String code, {String message = 'x', int? retryAfter}) => {
      'error': {'code': code, 'message': message, if (retryAfter != null) 'retry_after': retryAfter},
    };
