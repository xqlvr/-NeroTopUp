import 'package:flutter/services.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nerofy/core/api/api_client.dart';
import 'package:nerofy/core/api/token_store.dart';
import 'package:nerofy/core/config.dart';
import 'package:nerofy/data/auth_repository.dart';
import 'package:nerofy/data/catalog_repository.dart';
import 'package:nerofy/data/order_repository.dart';
import 'package:nerofy/demo/demo_state.dart';
import 'package:nerofy/state/catalog.dart';
import 'package:nerofy/state/orders.dart';
import 'package:nerofy/state/session.dart';

/// Seluruh dependensi app dirakit di satu tempat. Mode DEMO memakai repository lokal; selain itu API.
class Deps {
  Deps({required this.config, required this.session, required this.catalog, required this.orders, required this.app});

  final AppConfig config;
  final SessionController session;
  final CatalogController catalog;
  final OrderController orders;
  final AppCtl app;

  static Future<Deps> create(AppConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    final catalogJson = await rootBundle.loadString('assets/catalog.json');
    final active = (await rootBundle.loadString('assets/active_games.txt'))
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    return Deps.build(config: config, prefs: prefs, catalogJson: catalogJson, activeSlugs: active);
  }

  /// [authRepo]/[catalogRepo]/[tokenStore]/[dio] untuk tes.
  static Deps build({
    required AppConfig config,
    required SharedPreferences prefs,
    required String catalogJson,
    required List<String> activeSlugs,
    TokenStore? tokenStore,
    Dio? dio,
    AuthRepository? authRepo,
    CatalogRepository? catalogRepo,
    OrderRepository? orderRepo,
  }) {
    late final SessionController session;
    final AuthRepository auth;
    final CatalogRepository repo;
    final OrderRepository orderSource;
    if (config.demo) {
      auth = authRepo ?? DemoAuthRepository(prefs);
      repo = catalogRepo ?? DemoCatalogRepository(catalogJson);
      orderSource = orderRepo ?? const UnavailableOrderRepository();
    } else {
      final store = tokenStore ?? SecureTokenStore();
      final api = ApiClient(baseUrl: config.apiBaseUrl, store: store, dio: dio, onSessionExpired: () => session.onSessionExpired());
      auth = authRepo ?? ApiAuthRepository(api: api, store: store, prefs: prefs);
      repo = catalogRepo ?? ApiCatalogRepository(api: api, prefs: prefs, fallbackJson: catalogJson, activeSlugs: activeSlugs);
      orderSource = orderRepo ?? ApiOrderRepository(api);
    }
    session = SessionController(repo: auth, prefs: prefs);
    final catalog = CatalogController(repo);
    final orders = OrderController(orderSource);
    session.addListener(() {
      if (!session.signedIn) orders.clear(); // keluar akun: kosongkan pesanan pengguna sebelumnya
    });
    return Deps(config: config, session: session, catalog: catalog, orders: orders, app: AppCtl(prefs: prefs, session: session, catalog: catalog));
  }
}
