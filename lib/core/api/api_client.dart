import 'package:dio/dio.dart';
import 'package:nerofy/core/api/refresh_coordinator.dart';
import 'package:nerofy/core/api/token_store.dart';
import 'package:nerofy/core/errors.dart';

/// Klien HTTP untuk backend Nerofy. Menempelkan Bearer, memperbarui token otomatis (satu refresh bersama),
/// lalu mengulang permintaan sekali. Semua galat dipetakan ke [ApiException].
class ApiClient {
  ApiClient({required String baseUrl, required this.store, Dio? dio, this.onSessionExpired})
      : dio = (dio ?? Dio())
          ..options.baseUrl = baseUrl
          ..options.connectTimeout = const Duration(seconds: 6)
          ..options.receiveTimeout = const Duration(seconds: 20)
          ..options.headers['Accept'] = 'application/json' {
    _refresher = RefreshCoordinator(
      store: store,
      refresh: _doRefresh,
      onExpired: () => onSessionExpired?.call(),
    );
  }

  final Dio dio;
  final TokenStore store;
  final void Function()? onSessionExpired;
  late final RefreshCoordinator _refresher;

  /// [auth] false untuk endpoint publik (OTP, katalog). 304 dikembalikan apa adanya (untuk ETag).
  Future<Response<dynamic>> request(
    String method,
    String path, {
    Object? data,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
    bool auth = true,
  }) async {
    final used = auth ? (await store.read())?.access : null;
    var res = await _send(method, path, data, query, headers, used);

    if (auth && used != null && res.statusCode == 401 && _errorCode(res) == 'unauthenticated') {
      final ok = await _refresher.refreshAfter401(used);
      if (!ok) {
        throw const ApiException('session_expired', 'Sesi berakhir. Silakan masuk lagi.', status: 401);
      }
      final fresh = (await store.read())?.access;
      res = await _send(method, path, data, query, headers, fresh);
    }
    return _check(res);
  }

  Future<AuthTokens> _doRefresh(String refreshToken) async {
    final res = _check(await _send('POST', '/auth/refresh', {'refresh_token': refreshToken, 'device_name': 'Nerofy Android'}, null, null, null));
    return AuthTokens.fromJson((res.data as Map<String, dynamic>)['tokens'] as Map<String, dynamic>);
  }

  Future<Response<dynamic>> _send(
    String method,
    String path,
    Object? data,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
    String? token,
  ) async {
    try {
      return await dio.request<dynamic>(
        path,
        data: data,
        queryParameters: query,
        options: Options(
          method: method,
          headers: {...?headers, if (token != null) 'Authorization': 'Bearer $token'},
          validateStatus: (_) => true,
        ),
      );
    } on DioException catch (_) {
      throw const ApiException('network', 'Tidak bisa terhubung ke server.');
    }
  }

  String? _errorCode(Response<dynamic> res) {
    final d = res.data;
    if (d is Map && d['error'] is Map) return (d['error'] as Map)['code']?.toString();
    return null;
  }

  Response<dynamic> _check(Response<dynamic> res) {
    final s = res.statusCode ?? 0;
    if ((s >= 200 && s < 300) || s == 304) return res;
    final d = res.data;
    if (d is Map && d['error'] is Map) {
      final e = d['error'] as Map;
      throw ApiException(
        (e['code'] ?? 'http_$s').toString(),
        (e['message'] ?? 'Terjadi kesalahan.').toString(),
        status: s,
        retryAfter: (e['retry_after'] as num?)?.toInt(),
        fields: e['fields'] is Map ? Map<String, dynamic>.from(e['fields'] as Map) : null,
      );
    }
    throw ApiException('http_$s', s >= 500 ? 'Server sedang bermasalah.' : 'Permintaan ditolak.', status: s);
  }
}
