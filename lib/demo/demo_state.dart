import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nerofy/core/format.dart';
import 'package:nerofy/demo/mock_supplier.dart';
import 'package:nerofy/domain/models.dart';
import 'package:nerofy/state/catalog.dart';
import 'package:nerofy/state/session.dart';

/// Status mode DEMO (order, pembayaran, notifikasi, admin lokal, semuanya SIMULASI di perangkat)
/// plus fasad tipis ke sesi dan katalog supaya layar lama tetap sederhana.
class AppCtl extends ChangeNotifier {
  AppCtl({required this.prefs, required this.session, required this.catalog}) {
    notifOn = prefs.getBool('notifOn') ?? true;
    notifs = prefs.getStringList('notifs') ?? [];
    orders = (jsonDecode(prefs.getString('orders') ?? '[]') as List).map((e) => Order.fromJson(e as Map<String, dynamic>)).toList();
    priceOv = (jsonDecode(prefs.getString('prices') ?? '{}') as Map<String, dynamic>).map((k, v) => MapEntry(k, v as int));
    inactive = prefs.getStringList('inactive') ?? [];
    catalog.onLoaded = _applyOverrides;
    session.addListener(notifyListeners);
    catalog.addListener(notifyListeners);
  }

  final SharedPreferences prefs;
  final SessionController session;
  final CatalogController catalog;
  final supplier = MockSupplierService();

  List<Order> orders = [];
  List<String> notifs = [];
  List<String> inactive = [];
  Map<String, int> priceOv = {};
  bool notifOn = true;
  String busyId = '';

  // ---- fasad sesi & katalog ----
  List<Game> get games => catalog.games;
  Game? game(String id) => catalog.byId(id);
  bool get loggedIn => session.signedIn;
  bool get isAdmin => session.isAdmin;
  String get name => session.user?.name ?? '';
  String get email => session.user?.email ?? '';
  void finishOnboarding() => session.finishOnboarding();
  Future<void> logout() => session.logout();

  @override
  void dispose() {
    session.removeListener(notifyListeners);
    catalog.removeListener(notifyListeners);
    super.dispose();
  }

  void _applyOverrides(List<Game> list) {
    for (final g in list) {
      if (inactive.contains(g.id)) g.active = false;
      for (final p in g.products) {
        final v = priceOv[p.id];
        if (v != null) p.price = v;
      }
    }
  }

  void _commit() {
    prefs.setBool('notifOn', notifOn);
    prefs.setStringList('notifs', notifs);
    prefs.setString('orders', jsonEncode(orders.map((o) => o.toJson()).toList()));
    prefs.setString('prices', jsonEncode(priceOv));
    prefs.setStringList('inactive', inactive);
    notifyListeners();
  }

  void _n(String t) {
    if (notifOn) notifs.insert(0, '${fmt(DateTime.now())} • $t');
  }

  Order? order(String id) {
    for (final o in orders) {
      if (o.id == id) return o;
    }
    return null;
  }

  void setNotif(bool v) {
    notifOn = v;
    _commit();
  }

  void clearNotifs() {
    notifs = [];
    _commit();
  }

  Order createOrder(Game g, Product p, String uid, String sid) {
    final now = DateTime.now();
    var id = '';
    do {
      id = 'NRF-${now.millisecondsSinceEpoch.toRadixString(36).toUpperCase()}${Random().nextInt(1296).toRadixString(36).toUpperCase()}';
    } while (order(id) != null);
    final o = Order(
      id: id, gameId: g.id, gameName: g.name, item: p.label, userId: uid, serverId: sid,
      price: p.price, fee: kFee, createdAt: now, pid: p.id,
    );
    orders.insert(0, o);
    _n('Pesanan $id dibuat (DEMO)');
    _commit();
    return o;
  }

  /// Bonus top up pertama hanya sekali per ID pemain per paket (simulasi).
  bool claimed(String gid, String uid, String pid) => orders.any((o) =>
      o.gameId == gid && o.userId == uid && o.pid == pid && (o.status == 'paid' || o.status == 'processing' || o.status == 'success'));

  void setMethod(String id, String m) {
    final o = order(id);
    if (o != null && o.status == 'pending') {
      o.method = m;
      _commit();
    }
  }

  /// Hanya order PENDING yang bisa berubah; mencegah proses ganda.
  void pay(String id, String result) {
    final o = order(id);
    if (o == null || o.status != 'pending') return;
    o.status = result;
    o.updatedAt = DateTime.now();
    _n('Pembayaran $id: ${statusLabel[result]} (simulasi)');
    _commit();
  }

  Future<void> process(String id) async {
    final o = order(id);
    if (o == null || o.status != 'paid') return;
    o.status = 'processing';
    busyId = id;
    _commit();
    final r = await supplier.submitOrder(o);
    o.supplierRef = r.ref;
    o.note = r.note;
    if (r.status != 'processing') o.status = r.status;
    o.updatedAt = DateTime.now();
    busyId = '';
    _n('Pesanan $id: ${statusLabel[o.status]} (DEMO)');
    _commit();
  }

  Future<void> check(String id) async {
    final o = order(id);
    if (o == null || o.status != 'processing') return;
    busyId = id;
    notifyListeners();
    final r = await supplier.checkTransactionStatus(o.supplierRef);
    o.status = r.status;
    o.note = r.note;
    o.updatedAt = DateTime.now();
    busyId = '';
    _n('Pesanan $id: ${statusLabel[o.status]} (DEMO)');
    _commit();
  }

  void setStatus(String id, String s) {
    final o = order(id);
    if (o == null) return;
    o.status = s;
    o.updatedAt = DateTime.now();
    _commit();
  }

  void setPrice(Product p, int v) {
    p.price = v;
    priceOv[p.id] = v;
    _commit();
  }

  void toggleGame(Game g, bool v) {
    g.active = v;
    inactive = [for (final x in games) if (!x.active) x.id];
    _commit();
  }

  void reset() {
    priceOv = {};
    inactive = [];
    orders = [];
    notifs = [];
    _commit();
    catalog.load(force: true);
  }

  int get revenue => orders.where((o) => o.status == 'success').fold(0, (s, o) => s + o.total);
  int get profit => (revenue * 0.07).round();
  int count(List<String> st) => orders.where((o) => st.contains(o.status)).length;
}
