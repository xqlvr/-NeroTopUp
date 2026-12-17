import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nerofy/core/api/token_store.dart';
import 'package:nerofy/core/config.dart';
import 'package:nerofy/core/errors.dart';
import 'package:nerofy/data/auth_repository.dart';
import 'package:nerofy/data/catalog_repository.dart';
import 'package:nerofy/domain/models.dart';
import 'package:nerofy/domain/session_user.dart';
import 'package:nerofy/features/auth/login_page.dart';
import 'package:nerofy/state/deps.dart';
import 'package:nerofy/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuth implements AuthRepository {
  final sent = <String>[];
  final verifies = <String>[];

  @override
  Future<void> requestOtp(String email) async {
    sent.add(email);
  }

  @override
  Future<SessionUser> verifyOtp({required String email, required String code, String? name}) async {
    verifies.add('$email|$code|${name ?? ''}');
    if (code != '123456') throw const ApiException('otp_invalid', 'Kode salah atau sudah dipakai.', status: 422);
    if (name == null) throw const ApiException('name_required', 'Login pertama: nama wajib diisi.', status: 422);
    return SessionUser(email: email, name: name);
  }

  @override
  Future<SessionUser?> restore() async => null;

  @override
  Future<void> logout() async {}
}

class _FakeCatalog implements CatalogRepository {
  @override
  Future<CatalogResult> loadGames() async => const CatalogResult([]);

  @override
  Future<List<Product>> loadProducts(String slug) async => [];
}

Future<void> _pumpLogin(WidgetTester tester, _FakeAuth auth) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final deps = Deps.build(
    config: const AppConfig(demo: false, apiBaseUrl: 'http://x/api/v1'),
    prefs: prefs,
    catalogJson: '[]',
    activeSlugs: const [],
    tokenStore: MemoryTokenStore(),
    authRepo: auth,
    catalogRepo: _FakeCatalog(),
  );
  final router = GoRouter(routes: [
    GoRoute(path: '/', builder: (c, s) => const LoginPage()),
    GoRoute(path: '/home', builder: (c, s) => const Scaffold(body: Text('HOME'))),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [depsProvider.overrideWithValue(deps)],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('alur login pertama: email, kode, nama, lalu beranda', (tester) async {
    final auth = _FakeAuth();
    await _pumpLogin(tester, auth);

    await tester.enterText(find.byType(TextFormField), 'gamer@example.com');
    await tester.tap(find.text('Kirim Kode'));
    await tester.pumpAndSettle();
    expect(auth.sent, ['gamer@example.com']);
    expect(find.text('Verifikasi'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '123456');
    await tester.tap(find.text('Verifikasi'));
    await tester.pumpAndSettle();
    expect(find.text('Lanjut'), findsOneWidget); // server meminta nama

    await tester.enterText(find.byType(TextFormField), 'Budi');
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();

    expect(find.text('HOME'), findsOneWidget);
    expect(auth.verifies, ['gamer@example.com|123456|', 'gamer@example.com|123456|Budi']);
  });

  testWidgets('kode salah menampilkan pesan dan tetap di langkah kode', (tester) async {
    final auth = _FakeAuth();
    await _pumpLogin(tester, auth);

    await tester.enterText(find.byType(TextFormField), 'gamer@example.com');
    await tester.tap(find.text('Kirim Kode'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField), '000000');
    await tester.tap(find.text('Verifikasi'));
    await tester.pumpAndSettle();

    expect(find.text('Kode salah atau sudah dipakai.'), findsOneWidget);
    expect(find.text('Verifikasi'), findsOneWidget);
    expect(find.text('HOME'), findsNothing);

    // pindah halaman agar timer cooldown dibatalkan sebelum tes selesai
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('email tidak valid ditolak tanpa memanggil server', (tester) async {
    final auth = _FakeAuth();
    await _pumpLogin(tester, auth);

    await tester.enterText(find.byType(TextFormField), 'bukan-email');
    await tester.tap(find.text('Kirim Kode'));
    await tester.pumpAndSettle();

    expect(find.text('Email tidak valid'), findsOneWidget);
    expect(auth.sent, isEmpty);
  });
}
