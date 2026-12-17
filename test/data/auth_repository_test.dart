import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nerofy/core/api/api_client.dart';
import 'package:nerofy/core/api/token_store.dart';
import 'package:nerofy/core/errors.dart';
import 'package:nerofy/data/auth_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fakes.dart';

Map<String, dynamic> verifyOk() => {
      'user': {'id': 1, 'email': 'a@b.c', 'name': 'Budi', 'role': 'customer'},
      'tokens': tokensJson('a1', 'r1'),
    };

ApiAuthRepository repoWith(FakeAdapter a, MemoryTokenStore store, SharedPreferences prefs) => ApiAuthRepository(
      api: ApiClient(baseUrl: 'http://x/api/v1', store: store, dio: Dio()..httpClientAdapter = a),
      store: store,
      prefs: prefs,
    );

void main() {
  late SharedPreferences prefs;
  late MemoryTokenStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    store = MemoryTokenStore();
  });

  test('verifyOtp menyimpan token, mengirim nama, dan menyimpan profil', () async {
    Object? sent;
    final repo = repoWith(FakeAdapter((o) async {
      sent = o.data;
      return jsonBody(verifyOk(), 200);
    }), store, prefs);

    final u = await repo.verifyOtp(email: ' a@b.c ', code: '123456', name: 'Budi');

    expect(u.name, 'Budi');
    expect((await store.read())!.access, 'a1');
    expect((sent as Map)['name'], 'Budi');
    expect((sent as Map)['email'], 'a@b.c');
  });

  test('name_required dari server diteruskan dan tidak menyimpan token', () async {
    final repo = repoWith(FakeAdapter((o) async => jsonBody(errorJson('name_required'), 422)), store, prefs);
    await expectLater(
      repo.verifyOtp(email: 'a@b.c', code: '123456'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'name_required')),
    );
    expect(await store.read(), isNull);
  });

  test('restore tanpa token tidak memanggil jaringan', () async {
    final repo = repoWith(FakeAdapter((o) async => throw StateError('tidak boleh dipanggil')), store, prefs);
    expect(await repo.restore(), isNull);
  });

  test('restore saat offline memakai profil tersimpan dan mempertahankan token', () async {
    await repoWith(FakeAdapter((o) async => jsonBody(verifyOk(), 200)), store, prefs).verifyOtp(email: 'a@b.c', code: '123456', name: 'Budi');

    final offline = repoWith(FakeAdapter((o) async => throw DioException(requestOptions: o, type: DioExceptionType.connectionError)), store, prefs);
    final u = await offline.restore();

    expect(u!.email, 'a@b.c');
    expect(await store.read(), isNotNull);
  });

  test('restore dengan refresh token yang sudah dicabut membersihkan sesi', () async {
    await store.write(const AuthTokens(access: 'old', refresh: 'r1'));
    final repo = repoWith(FakeAdapter((o) async {
      if (o.path == '/auth/refresh') return jsonBody(errorJson('refresh_invalid'), 401);
      return jsonBody(errorJson('unauthenticated'), 401);
    }), store, prefs);

    expect(await repo.restore(), isNull);
    expect(await store.read(), isNull);
  });

  test('logout membersihkan token walau server gagal', () async {
    await store.write(const AuthTokens(access: 'a', refresh: 'r'));
    final repo = repoWith(FakeAdapter((o) async => throw DioException(requestOptions: o, type: DioExceptionType.connectionError)), store, prefs);
    await repo.logout();
    expect(await store.read(), isNull);
  });

  group('DemoAuthRepository', () {
    test('kode salah ditolak, login pertama butuh nama, admin berperan admin', () async {
      final repo = DemoAuthRepository(prefs);
      await expectLater(repo.verifyOtp(email: 'x@y.z', code: '000000'), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'otp_invalid')));
      await expectLater(repo.verifyOtp(email: 'x@y.z', code: '123456'), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'name_required')));

      final u = await repo.verifyOtp(email: 'x@y.z', code: '123456', name: 'Xena');
      expect(u.name, 'Xena');
      expect((await repo.verifyOtp(email: 'x@y.z', code: '123456')).name, 'Xena'); // sudah terdaftar

      final admin = await repo.verifyOtp(email: DemoAuthRepository.adminEmail, code: '123456');
      expect(admin.role, 'admin');
      expect((await repo.restore())!.role, 'admin');
      await repo.logout();
      expect(await repo.restore(), isNull);
    });
  });
}
