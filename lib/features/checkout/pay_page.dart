import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nerofy/core/format.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/state/providers.dart';

class _QrPainter extends CustomPainter {
  final int seed;
  _QrPainter(this.seed);
  @override
  void paint(Canvas c, Size s) {
    const n = 21;
    final cell = s.width / n;
    final r = Random(seed);
    final p = Paint()..color = kText;
    bool finder(int x, int y) => (x < 7 && y < 7) || (x > n - 8 && y < 7) || (x < 7 && y > n - 8);
    for (var x = 0; x < n; x++) {
      for (var y = 0; y < n; y++) {
        if (finder(x, y)) {
          final fx = x < 7 ? x : x - (n - 7);
          final fy = y < 7 ? y : y - (n - 7);
          final edge = fx == 0 || fx == 6 || fy == 0 || fy == 6;
          final core = fx >= 2 && fx <= 4 && fy >= 2 && fy <= 4;
          if (edge || core) c.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell), p);
        } else if (r.nextBool()) {
          c.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell), p);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrPainter o) => o.seed != seed;
}

class PayPage extends ConsumerStatefulWidget {
  final String id, m;
  const PayPage(this.id, this.m, {super.key});
  @override
  ConsumerState<PayPage> createState() => _PayState();
}

class _PayState extends ConsumerState<PayPage> {
  String bank = 'Bank A', wallet = 'E-Wallet A';
  @override
  Widget build(BuildContext context) {
    final a = ref.watch(appProvider);
    final o = a.order(widget.id);
    if (o == null) return const Pg('Pembayaran', EmptyState(Icons.error_outline, 'Pesanan tidak ditemukan'));
    final num = o.id.codeUnits.fold<int>(7, (p, c) => (p * 31 + c) % 100000000);
    final label = {'qris': 'QRIS (DEMO)', 'bank': 'Transfer Bank (DEMO)', 'ewallet': 'E-Wallet (DEMO)'}[widget.m] ?? 'Pembayaran';
    if (o.status != 'pending') {
      return Pg(label, Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Center(child: StatusChip(o.status)),
        gap(16),
        Padding(padding: const EdgeInsets.all(20), child: Btn('Lihat Detail Pesanan', () => context.go('/order/${o.id}'))),
      ]));
    }
    Widget body;
    if (widget.m == 'qris') {
      body = Column(children: [
        Container(
          width: 220, height: 220, padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kBorder), borderRadius: BorderRadius.circular(18)),
          child: CustomPaint(painter: _QrPainter(num)),
        ),
        gap(10),
        const Text('DEMO — BUKAN KODE QRIS ASLI', style: TextStyle(color: kErr, fontWeight: FontWeight.w700, fontSize: 12)),
      ]);
    } else if (widget.m == 'bank') {
      body = Column(children: [
        Wrap(spacing: 8, children: [for (final b in ['Bank A', 'Bank B', 'Bank C']) ChoiceChip(label: Text(b), selected: bank == b, onSelected: (_) => setState(() => bank = b))]),
        gap(12),
        Box(child: Column(children: [KV('Bank (fiktif)', bank), KV('Nomor VA (DEMO)', 'DEMO-${num.toString().padLeft(8, '0')}'), const Text('Nomor ini fiktif, jangan transfer uang.', style: TextStyle(color: kErr, fontSize: 12))])),
      ]);
    } else {
      body = Column(children: [
        Wrap(spacing: 8, children: [for (final w in ['E-Wallet A', 'E-Wallet B', 'E-Wallet C']) ChoiceChip(label: Text(w), selected: wallet == w, onSelected: (_) => setState(() => wallet = w))]),
        gap(12),
        Box(child: Column(children: [KV('Dompet (fiktif)', wallet), KV('Nomor (DEMO)', '0800-DEMO-${num % 10000}')])),
      ]);
    }
    return Pg(
      label,
      ListView(padding: const EdgeInsets.all(20), children: [
        const DemoBanner(text: 'DEMO: Tidak ada pembayaran nyata. Gunakan tombol simulasi di bawah.'),
        gap(16),
        Center(child: Text(rp(o.total), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800))),
        gap(16),
        body,
        gap(24),
        Btn('Simulasikan Pembayaran Berhasil', () {
          a.pay(o.id, 'paid');
          context.pushReplacement('/success/${o.id}');
        }, color: kOk),
        gap(10),
        Btn('Simulasikan Pembayaran Gagal', () {
          a.pay(o.id, 'failed');
          context.go('/order/${o.id}');
        }, color: kErr),
        gap(10),
        Btn('Simulasikan Pembayaran Kedaluwarsa', () {
          a.pay(o.id, 'expired');
          context.go('/order/${o.id}');
        }, secondary: true),
      ]),
    );
  }
}
