import 'package:flutter/material.dart';

const int kFee = 1000;
const statusLabel = {
  'pending': 'Menunggu',
  'paid': 'Dibayar',
  'processing': 'Diproses',
  'success': 'Berhasil',
  'failed': 'Gagal',
  'refunded': 'Dikembalikan',
  'expired': 'Kedaluwarsa',
};


class Product {
  final String id, label, group;
  final bool first;
  int price;
  Product(this.id, this.label, this.price, {this.group = 'Nominal Reguler', this.first = false});

  /// Produk dari API backend: id = SKU stabil.
  factory Product.fromApi(Map<String, dynamic> j) {
    const groups = {'first_topup': 'Bonus Top Up Pertama (2x)', 'pass': 'Pass & Membership', 'regular': 'Nominal Reguler'};
    return Product(
      j['sku'] as String,
      j['name'] as String,
      (j['price'] as num).toInt(),
      group: groups[j['kind']] ?? 'Nominal Reguler',
      first: j['is_first_topup'] == true,
    );
  }
}

class Game {
  final String id, name, category, desc, idLabel, image;
  final RegExp idRegex;
  final IconData icon;
  final Color color;
  final bool needsServer, popular;
  bool active;
  List<Product> products;
  bool productsLoaded;
  Game({
    required this.id,
    required this.name,
    required this.category,
    required this.desc,
    required this.idLabel,
    required this.idRegex,
    required this.icon,
    required this.color,
    required this.products,
    required this.image,
    this.needsServer = false,
    this.popular = false,
    this.active = true,
    this.productsLoaded = false,
  });

  factory Game.fromJson(Map<String, dynamic> j) {
    final id = j['id'] as String;
    final pr = <Product>[];
    var i = 0;
    for (final x in j['p'] as List) {
      final r = x as List;
      pr.add(Product('$id-$i', r[0] as String, r[1] as int, group: _groups[r[2] as int], first: r[2] == 0));
      i++;
    }
    final cat = j['cat'] as String;
    return Game(
      id: id, name: j['name'] as String, category: cat, desc: j['d'] as String,
      idLabel: j['idl'] as String, idRegex: RegExp(j['idr'] as String),
      icon: _catIcons[cat] ?? Icons.sports_esports_outlined, color: Color(j['c'] as int),
      needsServer: j['srv'] == 1, popular: j['pop'] == 1, image: 'assets/games/$id.png', products: pr, productsLoaded: true,
    );
  }

  /// Game dari API backend (daftar game tidak menyertakan produk; dimuat per game).
  factory Game.fromApi(Map<String, dynamic> j) {
    final slug = j['slug'] as String;
    final cat = (j['category'] as Map<String, dynamic>)['name'] as String;
    final rgb = int.tryParse(((j['color'] ?? '') as String).replaceAll('#', ''), radix: 16);
    return Game(
      id: slug,
      name: j['name'] as String,
      category: cat,
      desc: (j['description'] ?? '') as String,
      idLabel: (j['id_label'] ?? 'User ID') as String,
      idRegex: RegExp((j['id_regex'] ?? '^.+\$') as String),
      icon: _catIcons[cat] ?? Icons.sports_esports_outlined,
      color: rgb == null ? const Color(0xFF4778E8) : Color(0xFF000000 | rgb),
      needsServer: j['needs_server'] == true,
      popular: j['popular'] == true,
      image: (j['image_path'] ?? 'assets/games/$slug.png') as String,
      products: <Product>[],
    );
  }
}

const _groups = ['Bonus Top Up Pertama (2x)', 'Pass & Membership', 'Nominal Reguler'];
const _catIcons = <String, IconData>{
  'MOBA': Icons.shield_outlined,
  'Battle Royale': Icons.military_tech_outlined,
  'FPS': Icons.gps_fixed,
  'RPG': Icons.auto_awesome_outlined,
  'Strategi': Icons.castle_outlined,
  'Kasual': Icons.extension_outlined,
  'Kartu & Board': Icons.style_outlined,
  'Olahraga & Balap': Icons.sports_soccer_outlined,
  'Voucher': Icons.card_giftcard_outlined,
};

class Order {
  final String id, gameId, gameName, item, userId, serverId, pid;
  final int price, fee;
  String method, status, supplierRef, note;
  final DateTime createdAt;
  DateTime updatedAt;
  Order({
    required this.id, required this.gameId, required this.gameName, required this.item,
    required this.userId, required this.serverId, required this.price, required this.fee,
    required this.createdAt, this.pid = '', this.method = '', this.status = 'pending',
    this.supplierRef = '', this.note = '', DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? createdAt;
  int get total => price + fee;

  Map<String, dynamic> toJson() => {
        'id': id, 'gameId': gameId, 'gameName': gameName, 'item': item, 'userId': userId,
        'serverId': serverId, 'pid': pid, 'price': price, 'fee': fee, 'method': method, 'status': status,
        'ref': supplierRef, 'note': note,
        'created': createdAt.toIso8601String(), 'updated': updatedAt.toIso8601String(),
      };
  factory Order.fromJson(Map<String, dynamic> j) => Order(
        id: j['id'], gameId: j['gameId'], gameName: j['gameName'], item: j['item'],
        userId: j['userId'], serverId: j['serverId'], pid: (j['pid'] ?? '') as String, price: j['price'], fee: j['fee'],
        method: j['method'], status: j['status'], supplierRef: j['ref'], note: j['note'],
        createdAt: DateTime.parse(j['created']), updatedAt: DateTime.parse(j['updated']),
      );
}

