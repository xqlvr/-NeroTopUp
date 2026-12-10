import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nerofy/core/api/api_client.dart';
import 'package:nerofy/core/api/token_store.dart';
import 'package:nerofy/core/errors.dart';

import '../support/fakes.dart';

ApiClient client(FakeAdapter a, MemoryTokenStore s, {void Function()? onExpired}) =>
    ApiClient(baseUrl: 'http://x/api/v1', store: s, dio: Dio()..httpClientAdapter = a, onSessionExpired: onExpired);

void main() {
  test('3 permintaan paralel dengan access token kedaluwarsa memicu tepat 1 refresh', () async {
    var refreshCalls = 0;
    final store = MemoryTokenStore(const AuthTokens(access: 'old', refresh: 'r1'));
    final adapter = FakeAdapter((o) async {
      if (o.path == '/auth/refresh') {
        refreshCalls++;
        await Future<void>.delayed(const Duration(milliseconds: 30));
        return jsonBody({'tokens': tokensJson('new', 'r2')}, 200);
      }
      if (o.headers['Authorization'] == 'Bearer new') return jsonBody({'ok': true}, 200);
      return jsonBody(errorJson('unauthenticated'), 401);
    });
    final c = client(adapter, store);

    final rs = await Future.wait([c.request('GET', '/me'), c.request('GET', '/me'), c.request('GET', '/me')]);

    expect(refreshCalls, 1);
    expect(rs.every((r) => r.statusCode == 200), true);
    expect((await store.read())!.refresh, 'r2');
  });

  test('permintaan yang terlambat memakai token baru tanpa refresh kedua', () async {
    var refreshCalls = 0;
    final store = MemoryTokenStore(const AuthTokens(access: 'old', refresh: 'r1'));
    final adapter = FakeAdapter((o) async {
      if (o.path == '/auth/refresh') {
        refreshCalls++;
        return jsonBody({'tokens': tokensJson('new', 'r2')}, 200);
      }
      return o.headers['Authorization'] == 'Bearer new' ? jsonBody({'ok': true}, 200) : jsonBody(errorJson('unauthenticated'), 401);
    });
    final c = client(adapter, store);

    await c.request('GET', '/a');
    // simulasi permintaan lama yang baru menerima 401 setelah refresh selesai
    await store.write(const AuthTokens(access: 'new', refresh: 'r2'));
    final res = await c.request('GET', '/b');
    expect(res.statusCode, 200);
    expect(refreshCalls, 1);
  });

  test('refresh_invalid: token dihapus, sesi berakhir, onSessionExpired dipanggil', () async {
    var expired = 0;
    final store = MemoryTokenStore(const AuthTokens(access: 'old', refresh: 'r1'));
    final adapter = FakeAdapter((o) async {
      if (o.path == '/auth/refresh') return jsonBody(errorJson('refresh_reused'), 401);
      return jsonBody(errorJson('unauthenticated'), 401);
    });
    final c = client(adapter, store, onExpired: () => expired++);

    await expectLater(
      c.request('GET', '/me'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'session_expired')),
    );
    expect(await store.read(), isNull);
    expect(expired, 1);
  });

  test('jaringan putus saat refresh: token dipertahankan', () async {
    final store = MemoryTokenStore(const AuthTokens(access: 'old', refresh: 'r1'));
    final adapter = FakeAdapter((o) async {
      if (o.path == '/auth/refresh') {
        throw DioException(requestOptions: o, type: DioExceptionType.connectionError);
      }
      return jsonBody(errorJson('unauthenticated'), 401);
    });
    final c = client(adapter, store);

    await expectLater(c.request('GET', '/me'), throwsA(isA<ApiException>().having((e) => e.isNetwork, 'network', true)));
    expect((await store.read())!.refresh, 'r1');
  });

  test('endpoint publik tidak memicu refresh dan galat dipetakan', () async {
    final store = MemoryTokenStore();
    final adapter = FakeAdapter((o) async => jsonBody(errorJson('rate_limited', message: 'pelan', retryAfter: 42), 429));
    final c = client(adapter, store);

    await expectLater(
      c.request('POST', '/auth/otp/request', data: {'email': 'a@b.c'}, auth: false),
      throwsA(isA<ApiException>()
          .having((e) => e.code, 'code', 'rate_limited')
          .having((e) => e.retryAfter, 'retryAfter', 42)
          .having((e) => e.status, 'status', 429)),
    );
  });

  test('304 dikembalikan apa adanya dan galat server dianggap transient', () async {
    final store = MemoryTokenStore();
    var n = 0;
    final adapter = FakeAdapter((o) async => ++n == 1 ? ResponseBody.fromString('', 304) : ResponseBody.fromString('oops', 503));
    final c = client(adapter, store);

    final res = await c.request('GET', '/catalog/games', auth: false);
    expect(res.statusCode, 304);
    await expectLater(c.request('GET', '/catalog/games', auth: false), throwsA(isA<ApiException>().having((e) => e.isTransient, 'transient', true)));
  });

  test('friendlyError', () {
    expect(friendlyError(const ApiException('network', 'x')), contains('terhubung'));
    expect(friendlyError(const ApiException('rate_limited', 'x', retryAfter: 30)), contains('30 detik'));
    expect(friendlyError(const ApiException('otp_invalid', 'Kode salah.')), 'Kode salah.');
    expect(friendlyError(StateError('x')), contains('kesalahan'));
  });
}
