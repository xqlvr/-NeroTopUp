import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nerofy/core/api/api_client.dart';
import 'package:nerofy/core/api/token_store.dart';
import 'package:nerofy/core/errors.dart';
import 'package:nerofy/core/idempotency.dart';
import 'package:nerofy/data/order_repository.dart';

import '../support/fakes.dart';
import '../support/order_fixtures.dart';

ApiOrderRepository repoWith(FakeAdapter a) => ApiOrderRepository(ApiClient(
      baseUrl: 'http://x/api/v1',
      store: MemoryTokenStore(const AuthTokens(access: 'a', refresh: 'r')),
      dio: Dio()..httpClientAdapter = a,
    ));

void main() {
  test('createOrder mengirim Idempotency-Key dan hanya data target, lalu mem-parse pesanan', () async {
    RequestOptions? seen;
    final repo = repoWith(FakeAdapter((o) async {
      seen = o;
      return jsonBody({'data': orderJson()}, 201);
    }));

    final o = await repo.createOrder(sku: 'mobilelegends:86-diamonds', targetUserId: '123456789', targetServerId: '1234', idempotencyKey: 'nrf-abcdef12');

    expect(seen!.headers['Idempotency-Key'], 'nrf-abcdef12');
    expect(seen!.data, {'sku': 'mobilelegends:86-diamonds', 'target_user_id': '123456789', 'target_server_id': '1234'});
    expect(o.id, 'NRF-01TEST');
    expect(o.total, 22000);
    expect(o.payment, isNull);
    expect(o.isPending, true);
    expect(o.expiresAt!.year, 2030);
  });

  test('server id kosong tidak dikirim', () async {
    Object? body;
    final repo = repoWith(FakeAdapter((o) async {
      body = o.data;
      return jsonBody({'data': orderJson()}, 201);
    }));
    await repo.createOrder(sku: 's', targetUserId: '1', targetServerId: '', idempotencyKey: 'nrf-abcdef12');
    expect((body as Map).containsKey('target_server_id'), false);
  });

  test('channels, pay, getOrder, listOrders dipetakan', () async {
    final repo = repoWith(FakeAdapter((o) async {
      if (o.path.endsWith('/channels')) {
        return jsonBody({
          'data': [
            {'code': 'bca_va', 'name': 'Virtual Account BCA', 'type': 'va', 'bank': 'BCA', 'fee': 1000, 'total': 23000, 'expiry_minutes': 60},
            {'code': 'gopay', 'name': 'GoPay', 'type': 'ewallet', 'bank': null, 'fee': 1000, 'total': 23000, 'expiry_minutes': 15},
          ]
        }, 200);
      }
      if (o.method == 'POST') return jsonBody({'data': orderJson(fee: 1000, payment: paymentJson())}, 200);
      if (o.path == '/orders') return jsonBody({'data': [orderJson(id: 'NRF-B'), orderJson(id: 'NRF-A', status: 'success')]}, 200);
      return jsonBody({'data': orderJson(status: 'paid')}, 200);
    }));

    final ch = await repo.channels('NRF-01TEST');
    expect(ch.map((c) => c.code), ['bca_va', 'gopay']);
    expect(ch.last.expiryMinutes, 15);
    expect(ch.first.total, 23000);

    final paid = await repo.pay('NRF-01TEST', 'bca_va');
    expect(paid.adminFee, 1000);
    expect(paid.payment!.vaNumber, '881234567890');
    expect(paid.payment!.bank, 'BCA');
    expect(paid.payment!.provider, 'mock');

    expect((await repo.getOrder('NRF-01TEST')).status, 'paid');
    final list = await repo.listOrders();
    expect(list.map((o) => o.id), ['NRF-B', 'NRF-A']);
    expect(list.last.isTerminal, true);
  });

  test('galat idempotensi dari server diteruskan sebagai ApiException', () async {
    final repo = repoWith(FakeAdapter((o) async => jsonBody(errorJson('idempotency_conflict'), 422)));
    await expectLater(
      repo.createOrder(sku: 's', targetUserId: '1', idempotencyKey: 'nrf-abcdef12'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'idempotency_conflict')),
    );
  });

  test('status akhir dan kunci idempotensi', () {
    for (final s in ['success', 'failed', 'expired', 'refunded']) {
      expect(orderOf(s).isTerminal, true, reason: s);
    }
    for (final s in ['pending', 'paid', 'processing']) {
      expect(orderOf(s).isTerminal, false, reason: s);
    }
    final a = newIdempotencyKey();
    expect(RegExp(r'^[A-Za-z0-9_-]{8,64}$').hasMatch(a), true);
    expect(a, isNot(newIdempotencyKey()));
  });

  test('UnavailableOrderRepository (DEMO) menolak membuat pesanan dan riwayatnya kosong', () async {
    const repo = UnavailableOrderRepository();
    expect(await repo.listOrders(), isEmpty);
    await expectLater(repo.createOrder(sku: 's', targetUserId: '1', idempotencyKey: 'nrf-abcdef12'), throwsA(isA<ApiException>()));
  });
}
