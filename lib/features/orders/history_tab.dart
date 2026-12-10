import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/domain/models.dart';
import 'package:nerofy/features/orders/order_tile.dart';
import 'package:nerofy/state/providers.dart';

class HistoryTab extends ConsumerStatefulWidget {
  const HistoryTab({super.key});
  @override
  ConsumerState<HistoryTab> createState() => _HistState();
}

class _HistState extends ConsumerState<HistoryTab> {
  String q = '', st = 'all';
  @override
  Widget build(BuildContext context) {
    final a = ref.watch(appProvider);
    final list = a.orders
        .where((o) => (st == 'all' || o.status == st) && '${o.id} ${o.gameName} ${o.item}'.toLowerCase().contains(q.toLowerCase()))
        .toList();
    return ListView(padding: const EdgeInsets.all(20), children: [
      const Text('Riwayat Transaksi', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
      gap(12),
      TextField(
        onChanged: (v) => setState(() => q = v),
        decoration: InputDecoration(
          hintText: 'Cari ID / game', prefixIcon: const Icon(Icons.search), filled: true, fillColor: kBg2,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        ),
      ),
      gap(10),
      SizedBox(
        height: 40,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final s in ['all', ...statusLabel.keys])
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(label: Text(s == 'all' ? 'Semua' : statusLabel[s]!), selected: st == s, onSelected: (_) => setState(() => st = s)),
            ),
        ]),
      ),
      gap(14),
      if (list.isEmpty)
        const SizedBox(height: 280, child: EmptyState(Icons.receipt_long_outlined, 'Tidak ada transaksi'))
      else
        for (final o in list) OrderTile(o),
    ]);
  }
}
