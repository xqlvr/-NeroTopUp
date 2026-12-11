import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nerofy/core/api/token_store.dart';
import 'package:nerofy/core/config.dart';
import 'package:nerofy/data/catalog_repository.dart';
import 'package:nerofy/domain/models.dart';
import 'package:nerofy/features/game/products_page.dart';
import 'package:nerofy/state/deps.dart';
import 'package:nerofy/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Repo implements CatalogRepository {
  @override
  Future<CatalogResult> loadGames() async => CatalogResult([
        Game(id: 'g1', name: 'G1', category: 'MOBA', desc: '', idLabel: 'ID', idRegex: RegExp('.*'), icon: Icons.home, color: Colors.blue, image: 'x', products: []),
      ]);

  @override
  Future<List<Product>> loadProducts(String slug) async => [
        Product('g1:a', '50 + 50 Bonus Diamonds', 14000, group: 'Bonus Top Up Pertama (2x)', first: true),
        Product('g1:b', 'Starlight Member', 150000, group: 'Pass & Membership'),
        Product('g1:c', '86 Diamonds', 22000),
      ];
}

void main() {
  testWidgets('produk dimuat per game, dikelompokkan, dan tombol Lanjut aktif setelah memilih', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final deps = Deps.build(
      config: const AppConfig(demo: false, apiBaseUrl: 'http://x/api/v1'),
      prefs: await SharedPreferences.getInstance(),
      catalogJson: '[]',
      activeSlugs: const [],
      tokenStore: MemoryTokenStore(),
      catalogRepo: _Repo(),
    );
    await deps.catalog.load();
    expect(deps.catalog.byId('g1')!.productsLoaded, false);

    await tester.pumpWidget(ProviderScope(
      overrides: [depsProvider.overrideWithValue(deps)],
      child: const MaterialApp(home: ProductsPage('g1')),
    ));
    await tester.pumpAndSettle();

    expect(deps.catalog.byId('g1')!.productsLoaded, true);
    expect(find.text('Bonus Top Up Pertama (2x)'), findsOneWidget);
    expect(find.text('Pass & Membership'), findsOneWidget);
    expect(find.text('Nominal Reguler'), findsOneWidget);

    FilledButton next() => tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Lanjut'));
    expect(next().onPressed, isNull);
    await tester.tap(find.text('86 Diamonds'));
    await tester.pump();
    expect(next().onPressed, isNotNull);
  });
}
