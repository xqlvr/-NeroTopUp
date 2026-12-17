import 'package:flutter_test/flutter_test.dart';
import 'package:nerofy/core/errors.dart';
import 'package:nerofy/data/order_repository.dart';
import 'package:nerofy/domain/server_order.dart';
import 'package:nerofy/state/orders.dart';

import '../support/order_fixtures.dart';

class _Repo implements OrderRepository {
  final created = <String>[];
  bool failList = false;
  int n = 0;

  @override
  Future<ServerOrder> createOrder({required String sku, required String targetUserId, String? targetServerId, required String idempotencyKey}) async {
    created.add(idempotencyKey);
    return ServerOrder.fromJson(orderJson(id: 'NRF-${++n}'));
  }

  @override
  Future<List<PaymentChannel>> channels(String orderId) async => const [];

  @override
  Future<ServerOrder> pay(String orderId, String channel) async =>
      ServerOrder.fromJson(orderJson(id: orderId, fee: 1000, payment: paymentJson(channel: channel)));

  @override
  Future<ServerOrder> getOrder(String orderId) async => ServerOrder.fromJson(orderJson(id: orderId, status: 'success'));

  @override
  Future<List<ServerOrder>> listOrders() async {
    if (failList) throw const ApiException('network', 'x');
    return [orderOf('success', id: 'NRF-OLD')];
  }
}

void main() {
  test('pesanan baru di atas, bayar dan fetch memperbarui pesanan yang sama', () async {
    final c = OrderController(_Repo());
    var notified = 0;
    c.addListener(() => notified++);

    final a = await c.createOrder(sku: 's', targetUserId: '1', idempotencyKey: 'k1');
    final b = await c.createOrder(sku: 's', targetUserId: '1', idempotencyKey: 'k2');
    expect(c.orders.map((o) => o.id), [b.id, a.id]);

    await c.pay(a.id, 'bca_va');
    expect(c.byId(a.id)!.payment!.channel, 'bca_va');
    expect(c.byId(a.id)!.total, 23000);
    expect(c.orders.length, 2);

    await c.fetch(a.id);
    expect(c.byId(a.id)!.status, 'success');
    expect(notified >= 4, true);
  });

  test('refresh memuat riwayat, mencatat galat, dan clear mengosongkan', () async {
    final repo = _Repo();
    final c = OrderController(repo);
    await c.refresh();
    expect(c.orders.single.id, 'NRF-OLD');

    repo.failList = true;
    await c.refresh();
    expect(c.error, contains('terhubung'));

    c.clear();
    expect(c.orders, isEmpty);
    expect(c.error, isNull);
  });
}
