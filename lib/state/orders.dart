import 'package:flutter/material.dart';
import 'package:nerofy/core/errors.dart';
import 'package:nerofy/data/order_repository.dart';
import 'package:nerofy/domain/server_order.dart';

/// Pesanan milik pengguna dari server. Pesanan dibuat dan dibayar lewat server; app hanya menampilkan statusnya.
class OrderController extends ChangeNotifier {
  OrderController(this.repo);

  final OrderRepository repo;

  List<ServerOrder> orders = [];
  bool loading = false;
  String? error;

  ServerOrder? byId(String id) {
    for (final o in orders) {
      if (o.id == id) return o;
    }
    return null;
  }

  Future<void> refresh() async {
    if (loading) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      orders = await repo.listOrders();
    } catch (e) {
      error = friendlyError(e);
    }
    loading = false;
    notifyListeners();
  }

  Future<ServerOrder> createOrder({
    required String sku,
    required String targetUserId,
    String? targetServerId,
    required String idempotencyKey,
  }) async {
    final o = await repo.createOrder(
      sku: sku,
      targetUserId: targetUserId,
      targetServerId: targetServerId,
      idempotencyKey: idempotencyKey,
    );
    _put(o);
    return o;
  }

  Future<List<PaymentChannel>> channels(String orderId) => repo.channels(orderId);

  Future<ServerOrder> pay(String orderId, String channel) async {
    final o = await repo.pay(orderId, channel);
    _put(o);
    return o;
  }

  Future<ServerOrder> fetch(String orderId) async {
    final o = await repo.getOrder(orderId);
    _put(o);
    return o;
  }

  /// Dipanggil saat keluar akun: pesanan pengguna lama tidak boleh terlihat oleh pengguna berikutnya.
  void clear() {
    orders = [];
    error = null;
    notifyListeners();
  }

  void _put(ServerOrder o) {
    final i = orders.indexWhere((x) => x.id == o.id);
    if (i >= 0) {
      orders[i] = o;
    } else {
      orders.insert(0, o);
    }
    notifyListeners();
  }
}
