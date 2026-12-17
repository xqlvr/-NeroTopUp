import 'package:nerofy/core/api/api_client.dart';
import 'package:nerofy/core/errors.dart';
import 'package:nerofy/domain/server_order.dart';

abstract class OrderRepository {
  /// Membuat pesanan. Kirim ulang dengan [idempotencyKey] yang sama = pesanan yang sama (aman untuk ulang/klik ganda).
  Future<ServerOrder> createOrder({
    required String sku,
    required String targetUserId,
    String? targetServerId,
    required String idempotencyKey,
  });

  Future<List<PaymentChannel>> channels(String orderId);
  Future<ServerOrder> pay(String orderId, String channel);
  Future<ServerOrder> getOrder(String orderId);
  Future<List<ServerOrder>> listOrders();
}

class ApiOrderRepository implements OrderRepository {
  ApiOrderRepository(this.api);

  final ApiClient api;

  @override
  Future<ServerOrder> createOrder({
    required String sku,
    required String targetUserId,
    String? targetServerId,
    required String idempotencyKey,
  }) async {
    final res = await api.request(
      'POST',
      '/orders',
      data: {
        'sku': sku,
        'target_user_id': targetUserId,
        if (targetServerId != null && targetServerId.isNotEmpty) 'target_server_id': targetServerId,
      },
      headers: {'Idempotency-Key': idempotencyKey},
    );
    return ServerOrder.fromJson((res.data as Map<String, dynamic>)['data'] as Map<String, dynamic>);
  }

  @override
  Future<List<PaymentChannel>> channels(String orderId) async {
    final res = await api.request('GET', '/orders/$orderId/channels');
    return ((res.data as Map<String, dynamic>)['data'] as List).map((e) => PaymentChannel.fromJson(e as Map<String, dynamic>)).toList();
  }

  @override
  Future<ServerOrder> pay(String orderId, String channel) async {
    final res = await api.request('POST', '/orders/$orderId/pay', data: {'channel': channel});
    return ServerOrder.fromJson((res.data as Map<String, dynamic>)['data'] as Map<String, dynamic>);
  }

  @override
  Future<ServerOrder> getOrder(String orderId) async {
    final res = await api.request('GET', '/orders/$orderId');
    return ServerOrder.fromJson((res.data as Map<String, dynamic>)['data'] as Map<String, dynamic>);
  }

  @override
  Future<List<ServerOrder>> listOrders() async {
    final res = await api.request('GET', '/orders', query: {'per_page': 50});
    return ((res.data as Map<String, dynamic>)['data'] as List).map((e) => ServerOrder.fromJson(e as Map<String, dynamic>)).toList();
  }
}

/// Mode DEMO memakai alur lokal (AppCtl), bukan server.
class UnavailableOrderRepository implements OrderRepository {
  const UnavailableOrderRepository();

  static const _error = ApiException('demo_mode', 'Fitur ini tidak tersedia di mode DEMO.');

  @override
  Future<ServerOrder> createOrder({required String sku, required String targetUserId, String? targetServerId, required String idempotencyKey}) async => throw _error;
  @override
  Future<List<PaymentChannel>> channels(String orderId) async => throw _error;
  @override
  Future<ServerOrder> pay(String orderId, String channel) async => throw _error;
  @override
  Future<ServerOrder> getOrder(String orderId) async => throw _error;
  @override
  Future<List<ServerOrder>> listOrders() async => const [];
}
