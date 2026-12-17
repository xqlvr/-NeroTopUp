import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nerofy/core/api/token_store.dart';
import 'package:nerofy/core/config.dart';
import 'package:nerofy/data/catalog_repository.dart';
import 'package:nerofy/data/order_repository.dart';
import 'package:nerofy/domain/models.dart';
import 'package:nerofy/state/deps.dart';
import 'package:nerofy/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeCatalogRepo implements CatalogRepository {
  FakeCatalogRepo(this.games);

  final List<Game> games;

  @override
  Future<CatalogResult> loadGames() async => CatalogResult(games);

  @override
  Future<List<Product>> loadProducts(String slug) async => [];
}

/// Deps mode server (non-DEMO) dengan repository palsu.
Future<Deps> testDeps({required OrderRepository orders, CatalogRepository? catalog}) async {
  SharedPreferences.setMockInitialValues({});
  return Deps.build(
    config: const AppConfig(demo: false, apiBaseUrl: 'http://x/api/v1'),
    prefs: await SharedPreferences.getInstance(),
    catalogJson: '[]',
    activeSlugs: const [],
    tokenStore: MemoryTokenStore(),
    orderRepo: orders,
    catalogRepo: catalog,
  );
}

Widget hostApp(Deps deps, GoRouter router) => ProviderScope(
      overrides: [depsProvider.overrideWithValue(deps)],
      child: MaterialApp.router(routerConfig: router),
    );
