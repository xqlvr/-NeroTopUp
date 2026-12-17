import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('assets/active_games.txt ada di catalog.json dan sinkron dengan backend/config/catalog.php', () {
    final txt = File('assets/active_games.txt').readAsLinesSync().map((s) => s.trim()).where((s) => s.isNotEmpty).toSet();
    final ids = (jsonDecode(File('assets/catalog.json').readAsStringSync()) as List).map((g) => (g as Map)['id'] as String).toSet();
    expect(txt.difference(ids), isEmpty, reason: 'slug aktif harus ada di catalog.json');

    final php = File('backend/config/catalog.php');
    if (!php.existsSync()) return;
    final block = RegExp(r"'active'\s*=>\s*\[(.*?)\]", dotAll: true).firstMatch(php.readAsStringSync())!.group(1)!;
    final slugs = RegExp(r"'([a-z0-9]+)'").allMatches(block).map((m) => m.group(1)!).toSet();
    expect(txt, slugs, reason: 'daftar game aktif app (fallback offline) harus sama dengan backend');
  });
}
