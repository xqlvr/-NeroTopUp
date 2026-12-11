import 'dart:convert';
import 'package:nerofy/domain/models.dart';

List<Game> parseCatalogJson(String json) =>
    (jsonDecode(json) as List).map((e) => Game.fromJson(e as Map<String, dynamic>)).toList();
