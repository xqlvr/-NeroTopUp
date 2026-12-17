import 'package:flutter/material.dart';
import 'package:nerofy/core/errors.dart';
import 'package:nerofy/data/catalog_repository.dart';
import 'package:nerofy/domain/models.dart';

class CatalogController extends ChangeNotifier {
  CatalogController(this.repo);

  final CatalogRepository repo;

  List<Game> games = [];
  bool loading = false;
  bool loaded = false;
  bool offline = false;
  String? error;

  /// Dipakai mode DEMO untuk menerapkan harga/status hasil edit admin setelah katalog dimuat.
  void Function(List<Game> games)? onLoaded;

  final Set<String> _loadingProducts = {};
  final Map<String, String> _productErrors = {};

  Game? byId(String id) {
    for (final g in games) {
      if (g.id == id) return g;
    }
    return null;
  }

  Future<void> load({bool force = false}) async {
    if (loading || (loaded && !force)) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final r = await repo.loadGames();
      games = r.games;
      offline = r.offline;
      loaded = true;
      onLoaded?.call(games);
    } catch (e) {
      error = friendlyError(e);
    }
    loading = false;
    notifyListeners();
  }

  bool productsLoading(String id) => _loadingProducts.contains(id);
  String? productsError(String id) => _productErrors[id];

  Future<void> ensureProducts(String id) async {
    final g = byId(id);
    if (g == null || g.productsLoaded || _loadingProducts.contains(id)) return;
    _loadingProducts.add(id);
    _productErrors.remove(id);
    notifyListeners();
    try {
      g.products = await repo.loadProducts(id);
      g.productsLoaded = true;
      onLoaded?.call([g]);
    } catch (e) {
      _productErrors[id] = friendlyError(e);
    }
    _loadingProducts.remove(id);
    notifyListeners();
  }
}
