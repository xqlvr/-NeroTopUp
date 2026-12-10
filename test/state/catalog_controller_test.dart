import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nerofy/core/errors.dart';
import 'package:nerofy/data/catalog_repository.dart';
import 'package:nerofy/domain/models.dart';
import 'package:nerofy/state/catalog.dart';

class _Repo implements CatalogRepository {
  int gameCalls = 0;
  bool failProducts = false;

  @override
  Future<CatalogResult> loadGames() async {
    gameCalls++;
    return CatalogResult([
      Game(id: 'g1', name: 'G1', category: 'MOBA', desc: '', idLabel: 'ID', idRegex: RegExp('.*'), icon: Icons.home, color: Colors.blue, image: 'x', products: []),
    ], offline: true);
  }

  @override
  Future<List<Product>> loadProducts(String slug) async {
    if (failProducts) throw const ApiException('network', 'x');
    return [Product('g1:a', 'A', 1000)];
  }
}

void main() {
  test('load sekali kecuali force, memberi tahu pendengar, dan menandai offline', () async {
    final repo = _Repo();
    final c = CatalogController(repo);
    var notified = 0;
    c.addListener(() => notified++);

    await c.load();
    await c.load();
    expect(repo.gameCalls, 1);
    expect(c.offline, true);
    expect(c.games.single.id, 'g1');
    expect(notified > 0, true);

    await c.load(force: true);
    expect(repo.gameCalls, 2);
  });

  test('ensureProducts mengisi produk sekali dan mencatat galat', () async {
    final repo = _Repo();
    final c = CatalogController(repo);
    await c.load();

    repo.failProducts = true;
    await c.ensureProducts('g1');
    expect(c.productsError('g1'), contains('terhubung'));
    expect(c.byId('g1')!.productsLoaded, false);

    repo.failProducts = false;
    await c.ensureProducts('g1');
    expect(c.productsError('g1'), isNull);
    expect(c.byId('g1')!.products.single.id, 'g1:a');
    expect(c.byId('g1')!.productsLoaded, true);
  });

  test('hook onLoaded dipanggil setelah katalog dimuat', () async {
    final c = CatalogController(_Repo());
    var hooked = 0;
    c.onLoaded = (g) => hooked += g.length;
    await c.load();
    expect(hooked, 1);
  });
}
