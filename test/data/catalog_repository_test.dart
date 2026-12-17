import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nerofy/core/api/api_client.dart';
import 'package:nerofy/core/api/token_store.dart';
import 'package:nerofy/core/errors.dart';
import 'package:nerofy/data/catalog_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fakes.dart';

final fallbackJson = jsonEncode([
  {'id': 'mobilelegends', 'name': 'Mobile Legends', 'cat': 'MOBA', 'd': 'x', 'idl': 'User ID', 'idr': r'^\d{6,12}$', 'srv': 1, 'pop': 1, 'c': 0xFF4778E8,
   'p': [['86 Diamonds', 22000, 2]]},
  {'id': 'tinygame', 'name': 'Tiny Game', 'cat': 'Kasual', 'd': 'x', 'idl': 'User ID', 'idr': r'^\d+$', 'srv': 0, 'pop': 0, 'c': 0xFF336699,
   'p': [['1 Coin', 1000, 2]]},
]);

Map<String, dynamic> gamesBody() => {
      'data': [
        {
          'slug': 'mobilelegends', 'name': 'Mobile Legends', 'category': {'slug': 'moba', 'name': 'MOBA'}, 'description': 'd',
          'id_label': 'User ID', 'id_regex': r'^\d{6,12}$', 'needs_server': true, 'popular': true, 'color': '#4778E8',
          'image_path': 'assets/games/mobilelegends.png', 'hero_path': null,
        }
      ],
      'meta': {'page': 1, 'per_page': 200, 'total': 1, 'last_page': 1},
    };

Map<String, dynamic> detailBody() => {
      'data': {
        ...(gamesBody()['data'] as List).first as Map<String, dynamic>,
        'products': [
          {'sku': 'mobilelegends:50-50-bonus-diamonds', 'name': '50 + 50 Bonus Diamonds', 'kind': 'first_topup', 'is_first_topup': true, 'price': 14000},
          {'sku': 'mobilelegends:starlight-member', 'name': 'Starlight Member', 'kind': 'pass', 'is_first_topup': false, 'price': 150000},
          {'sku': 'mobilelegends:86-diamonds', 'name': '86 Diamonds', 'kind': 'regular', 'is_first_topup': false, 'price': 22000},
        ],
      },
    };

ApiCatalogRepository repoWith(FakeAdapter a, SharedPreferences prefs) => ApiCatalogRepository(
      api: ApiClient(baseUrl: 'http://x/api/v1', store: MemoryTokenStore(), dio: Dio()..httpClientAdapter = a),
      prefs: prefs,
      fallbackJson: fallbackJson,
      activeSlugs: const ['mobilelegends'],
    );

FakeAdapter down() => FakeAdapter((o) async => throw DioException(requestOptions: o, type: DioExceptionType.connectionError));

void main() {
  late SharedPreferences prefs;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  test('memuat dari API, menyimpan ETag, lalu memakai 304 + cache', () async {
    final seen = <String?>[];
    final repo = repoWith(FakeAdapter((o) async {
      final inm = o.headers['If-None-Match'] as String?;
      seen.add(inm);
      return inm == '"v1"' ? ResponseBody.fromString('', 304) : jsonBody(gamesBody(), 200, headers: {'etag': ['"v1"']});
    }), prefs);

    final first = await repo.loadGames();
    final second = await repo.loadGames();

    expect(first.games.single.id, 'mobilelegends');
    expect(first.games.single.color, const Color(0xFF4778E8));
    expect(first.games.single.productsLoaded, false);
    expect(first.offline, false);
    expect(seen, [null, '"v1"']);
    expect(second.games.single.name, 'Mobile Legends');
    expect(second.offline, false);
  });

  test('server tidak terjangkau: pakai cache terakhir dan tandai offline', () async {
    await repoWith(FakeAdapter((o) async => jsonBody(gamesBody(), 200, headers: {'etag': ['"v1"']})), prefs).loadGames();
    final r = await repoWith(down(), prefs).loadGames();
    expect(r.offline, true);
    expect(r.games.single.id, 'mobilelegends');
  });

  test('tanpa cache: fallback catalog.json hanya untuk game aktif', () async {
    final r = await repoWith(down(), prefs).loadGames();
    expect(r.offline, true);
    expect(r.games.map((g) => g.id), ['mobilelegends']);
    expect(r.games.single.productsLoaded, true);
  });

  test('produk dari API dipetakan: sku sebagai id, grup, dan flag bonus pertama', () async {
    final repo = repoWith(FakeAdapter((o) async => jsonBody(detailBody(), 200, headers: {'etag': ['"d1"']})), prefs);
    final ps = await repo.loadProducts('mobilelegends');
    expect(ps.map((p) => p.id), ['mobilelegends:50-50-bonus-diamonds', 'mobilelegends:starlight-member', 'mobilelegends:86-diamonds']);
    expect(ps.first.first, true);
    expect(ps.first.group, 'Bonus Top Up Pertama (2x)');
    expect(ps[1].group, 'Pass & Membership');
    expect(ps[2].price, 22000);
  });

  test('404 (game nonaktif) tidak jatuh ke fallback', () async {
    final repo = repoWith(FakeAdapter((o) async => jsonBody(errorJson('not_found'), 404)), prefs);
    await expectLater(repo.loadProducts('tinygame'), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'not_found')));
  });

  test('produk saat offline: cache, lalu fallback', () async {
    await repoWith(FakeAdapter((o) async => jsonBody(detailBody(), 200, headers: {'etag': ['"d1"']})), prefs).loadProducts('mobilelegends');
    expect((await repoWith(down(), prefs).loadProducts('mobilelegends')).length, 3);

    SharedPreferences.setMockInitialValues({});
    final fresh = await SharedPreferences.getInstance();
    expect((await repoWith(down(), fresh).loadProducts('mobilelegends')).single.label, '86 Diamonds');
  });
}
