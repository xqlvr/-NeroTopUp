import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nerofy/core/api/api_client.dart';
import 'package:nerofy/core/errors.dart';
import 'package:nerofy/data/catalog_fallback.dart';
import 'package:nerofy/domain/models.dart';

class CatalogResult {
  const CatalogResult(this.games, {this.offline = false});

  final List<Game> games;

  /// true = data dari cache/fallback karena server tidak terjangkau.
  final bool offline;
}

abstract class CatalogRepository {
  Future<CatalogResult> loadGames();
  Future<List<Product>> loadProducts(String slug);
}

/// Mode DEMO: seluruh katalog dari assets/catalog.json.
class DemoCatalogRepository implements CatalogRepository {
  DemoCatalogRepository(this.catalogJson);

  final String catalogJson;

  @override
  Future<CatalogResult> loadGames() async => CatalogResult(parseCatalogJson(catalogJson));

  @override
  Future<List<Product>> loadProducts(String slug) async {
    for (final g in parseCatalogJson(catalogJson)) {
      if (g.id == slug) return g.products;
    }
    return [];
  }
}

/// Katalog dari API (ETag + cache). Bila server tidak terjangkau: cache terakhir, atau
/// assets/catalog.json (hanya game aktif) sebagai cadangan terakhir.
class ApiCatalogRepository implements CatalogRepository {
  ApiCatalogRepository({required this.api, required this.prefs, required this.fallbackJson, required this.activeSlugs});

  final ApiClient api;
  final SharedPreferences prefs;
  final String fallbackJson;
  final List<String> activeSlugs;

  static const _gamesKey = 'catalog.games';

  @override
  Future<CatalogResult> loadGames() async {
    try {
      final body = await _fetch('/catalog/games', _gamesKey, query: {'per_page': 200});
      return CatalogResult(_games(body));
    } on ApiException catch (e) {
      if (!e.isTransient) rethrow;
      final cached = _cached(_gamesKey);
      if (cached != null) return CatalogResult(_games(cached), offline: true);
      return CatalogResult(_fallbackGames(), offline: true);
    }
  }

  @override
  Future<List<Product>> loadProducts(String slug) async {
    final key = 'catalog.game.$slug';
    try {
      return _products(await _fetch('/catalog/games/$slug', key));
    } on ApiException catch (e) {
      if (!e.isTransient) rethrow; // mis. 404: game tidak aktif
      final cached = _cached(key);
      if (cached != null) return _products(cached);
      for (final g in _fallbackGames()) {
        if (g.id == slug) return g.products;
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _fetch(String path, String key, {Map<String, dynamic>? query}) async {
    final etag = prefs.getString('$key.etag');
    final cached = prefs.getString('$key.json');
    final res = await api.request(
      'GET',
      path,
      query: query,
      auth: false,
      headers: {if (etag != null && cached != null) 'If-None-Match': etag},
    );
    if (res.statusCode == 304 && cached != null) return jsonDecode(cached) as Map<String, dynamic>;
    final body = res.data as Map<String, dynamic>;
    final newTag = res.headers.value('etag');
    if (newTag != null) {
      await prefs.setString('$key.etag', newTag);
      await prefs.setString('$key.json', jsonEncode(body));
    }
    return body;
  }

  Map<String, dynamic>? _cached(String key) {
    final raw = prefs.getString('$key.json');
    return raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
  }

  List<Game> _games(Map<String, dynamic> body) =>
      (body['data'] as List).map((e) => Game.fromApi(e as Map<String, dynamic>)).toList();

  List<Product> _products(Map<String, dynamic> body) =>
      ((body['data'] as Map<String, dynamic>)['products'] as List).map((e) => Product.fromApi(e as Map<String, dynamic>)).toList();

  List<Game> _fallbackGames() => parseCatalogJson(fallbackJson).where((g) => activeSlugs.contains(g.id)).toList();
}
