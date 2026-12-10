import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nerofy/core/format.dart';
import 'package:nerofy/data/catalog_fallback.dart';
import 'package:nerofy/demo/mock_supplier.dart';
import 'package:nerofy/domain/models.dart';

late SharedPreferences prefs;

class AppCtl extends ChangeNotifier {
  List<Game> games = seedGames();
  List<Order> orders = [];
  Map<String, int> priceOv = {};
  List<String> notifs = [];
  bool onboarded = false, loggedIn = false, isAdmin = false, notifOn = true;
  String name = '', email = '', busyId = '';
  final supplier = MockSupplierService();

  AppCtl() {
    onboarded = prefs.getBool('onboarded') ?? false;
    loggedIn = prefs.getBool('loggedIn') ?? false;
    isAdmin = prefs.getBool('isAdmin') ?? false;
    notifOn = prefs.getBool('notifOn') ?? true;
    name = prefs.getString('name') ?? '';
    email = prefs.getString('email') ?? '';
    notifs = prefs.getStringList('notifs') ?? [];
    orders = (jsonDecode(prefs.getString('orders') ?? '[]') as List)
        .map((e) => Order.fromJson(e as Map<String, dynamic>))
        .toList();
    priceOv = (jsonDecode(prefs.getString('prices') ?? '{}') as Map<String, dynamic>).map((k, v) => MapEntry(k, v as int));
    final prices = priceOv;
    final off = prefs.getStringList('inactive') ?? [];
    for (final g in games) {
      g.active = !off.contains(g.id);
      for (final p in g.products) {
        final v = prices[p.id];
        if (v is int) p.price = v;
      }
    }
  }

  void _commit() {
    prefs.setBool('onboarded', onboarded);
    prefs.setBool('loggedIn', loggedIn);
    prefs.setBool('isAdmin', isAdmin);
    prefs.setBool('notifOn', notifOn);
    prefs.setString('name', name);
    prefs.setString('email', email);
    prefs.setStringList('notifs', notifs);
    prefs.setString('orders', jsonEncode(orders.map((o) => o.toJson()).toList()));
    prefs.setString('prices', jsonEncode(priceOv));
    prefs.setStringList('inactive', [for (final g in games) if (!g.active) g.id]);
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

  Game? game(String id) {
    for (final g in games) {
      if (g.id == id) return g;
    }
    return null;
  }

  void _session(String n, String e, bool admin) {
    name = n; email = e; isAdmin = admin; loggedIn = true;
    _commit();
  }

  String? login(String e, String p) {
    e = e.trim().toLowerCase();
    if (e == 'admin@nerofy.demo' && p == 'admin123') { _session('Admin Demo', e, true); return null; }
    if (e == 'user@nerofy.demo' && p == 'user123') { _session('Pengguna Demo', e, false); return null; }
    final u = (jsonDecode(prefs.getString('users') ?? '{}') as Map<String, dynamic>)[e];
    if (u != null && u['pass'] == p) { _session(u['name'] as String, e, false); return null; }
    return 'Email atau kata sandi salah';
  }

  String? register(String n, String e, String p) {
    e = e.trim().toLowerCase();
    final users = jsonDecode(prefs.getString('users') ?? '{}') as Map<String, dynamic>;
    if (users.containsKey(e) || e.endsWith('@nerofy.demo')) return 'Email sudah terdaftar';
    users[e] = {'name': n.trim(), 'pass': p};
    prefs.setString('users', jsonEncode(users));
    _session(n.trim(), e, false);
    return null;
  }

  void logout() { loggedIn = false; isAdmin = false; _commit(); }
  void finishOnboarding() { onboarded = true; _commit(); }
  void setNotif(bool v) { notifOn = v; _commit(); }
  void clearNotifs() { notifs = []; _commit(); }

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
    if (o != null && o.status == 'pending') { o.method = m; _commit(); }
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

  void setPrice(Product p, int v) { p.price = v; priceOv[p.id] = v; _commit(); }
  void toggleGame(Game g, bool v) { g.active = v; _commit(); }

  void reset() {
    games = seedGames();
    priceOv = {};
    orders = [];
    notifs = [];
    _commit();
  }

  int get revenue => orders.where((o) => o.status == 'success').fold(0, (s, o) => s + o.total);
  int get profit => (revenue * 0.07).round();
  int count(List<String> st) => orders.where((o) => st.contains(o.status)).length;
}

final appProvider = ChangeNotifierProvider<AppCtl>((ref) => AppCtl());
