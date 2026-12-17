import 'package:nerofy/core/errors.dart';
import 'package:nerofy/data/order_repository.dart';
import 'package:nerofy/domain/server_order.dart';

import 'order_fixtures.dart';

class FakeOrderRepo implements OrderRepository {
  FakeOrderRepo({this.order, this.channelList = const [], this.failFirstCreate = false});

  ServerOrder? order;
  List<PaymentChannel> channelList;
  bool failFirstCreate;
  final createKeys = <String>[];
  final payCalls = <String>[];

  @override
  Future<ServerOrder> createOrder({required String sku, required String targetUserId, String? targetServerId, required String idempotencyKey}) async {
    createKeys.add(idempotencyKey);
    if (failFirstCreate && createKeys.length == 1) throw const ApiException('network', 'x');
    return order!;
  }

  @override
  Future<List<PaymentChannel>> channels(String orderId) async => channelList;

  @override
  Future<ServerOrder> pay(String orderId, String channel) async {
    payCalls.add(channel);
    return order = ServerOrder.fromJson(orderJson(id: orderId, fee: 1000, payment: paymentJson(channel: channel)));
  }

  @override
  Future<ServerOrder> getOrder(String orderId) async => order!;

  @override
  Future<List<ServerOrder>> listOrders() async => order == null ? [] : [order!];
}
