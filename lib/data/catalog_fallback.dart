import 'dart:convert';
import 'package:nerofy/domain/models.dart';

/// Diisi dari assets/catalog.json saat aplikasi mulai (lihat main.dart).
String catalogJson = '[]';
List<Game> seedGames() =>
    (jsonDecode(catalogJson) as List).map((e) => Game.fromJson(e as Map<String, dynamic>)).toList();

List<Game> parseCatalogJson(String json) =>
    (jsonDecode(json) as List).map((e) => Game.fromJson(e as Map<String, dynamic>)).toList();
