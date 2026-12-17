import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nerofy/core/format.dart';
import 'package:nerofy/data/auth_repository.dart';
import 'package:nerofy/data/catalog_repository.dart';
import 'package:nerofy/demo/demo_state.dart';
import 'package:nerofy/domain/models.dart';
import 'package:nerofy/state/catalog.dart';
import 'package:nerofy/state/session.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences prefs;
  late AppCtl app;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    final json = File('assets/catalog.json').readAsStringSync();
    final session = SessionController(repo: DemoAuthRepository(prefs), prefs: prefs);
    final catalog = CatalogController(DemoCatalogRepository(json));
    app = AppCtl(prefs: prefs, session: session, catalog: catalog);
    await catalog.load();
  });

  test('format rupiah', () => expect(rp(1500000), 'Rp1.500.000'));

  test('katalog DEMO: 200+ game dengan gambar, paket, dan bonus', () {
    expect(app.games.length >= 200, true);
    expect(app.games.every((g) => g.products.isNotEmpty && g.productsLoaded && File(g.image).existsSync()), true);
    final ml = app.games.firstWhere((g) => g.name == 'Mobile Legends');
    expect(ml.products.any((p) => p.first), true);
    expect(ml.products.any((p) => p.label == 'Starlight Member'), true);
    expect(ml.products.any((p) => p.label == 'Weekly Diamond Pass'), true);
  });

  test('siklus order, anti proses ganda, dan klaim bonus pertama', () {
    final g = app.games.firstWhere((x) => x.name == 'Mobile Legends');
    final p = g.products.firstWhere((x) => x.first);
    final o = app.createOrder(g, p, '123456789', '1234');
    expect(o.status, 'pending');
    expect(o.total, p.price + kFee);
    expect(app.claimed(g.id, '123456789', p.id), false);
    app.pay(o.id, 'paid');
    expect(app.order(o.id)!.status, 'paid');
    app.pay(o.id, 'failed');
    expect(app.order(o.id)!.status, 'paid');
    expect(app.claimed(g.id, '123456789', p.id), true);
    expect(app.claimed(g.id, '987654321', p.id), false);
  });

  test('login DEMO lewat OTP: admin, lalu keluar', () async {
    expect(app.loggedIn, false);
    await app.session.verifyOtp('admin@nerofy.demo', '123456');
    expect(app.loggedIn, true);
    expect(app.isAdmin, true);
    expect(app.name, 'Admin Demo');
    await app.logout();
    expect(app.loggedIn, false);
  });

  test('harga hasil edit admin diterapkan lagi saat katalog dimuat ulang; reset membersihkannya', () async {
    final g = app.games.firstWhere((x) => x.name == 'Mobile Legends');
    app.setPrice(g.products.last, 12345);
    await app.catalog.load(force: true);
    expect(app.game(g.id)!.products.last.price, 12345);

    app.toggleGame(app.game(g.id)!, false);
    await app.catalog.load(force: true);
    expect(app.game(g.id)!.active, false);

    app.reset();
    await pumpEventQueue();
    expect(app.game(g.id)!.products.last.price, isNot(12345));
    expect(app.game(g.id)!.active, true);
  });
}
