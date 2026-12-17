import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/domain/models.dart';
import 'package:nerofy/features/orders/server_order_tile.dart';
import 'package:nerofy/state/providers.dart';

class ServerHistoryTab extends ConsumerStatefulWidget {
  const ServerHistoryTab({super.key});

  @override
  ConsumerState<ServerHistoryTab> createState() => _ServerHistoryState();
}

class _ServerHistoryState extends ConsumerState<ServerHistoryTab> {
  String q = '', st = 'all';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(ordersProvider).refresh());
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(ordersProvider);
    final list = c.orders
        .where((o) => (st == 'all' || o.status == st) && '${o.id} ${o.gameName} ${o.productName}'.toLowerCase().contains(q.toLowerCase()))
        .toList();
    return RefreshIndicator(
      onRefresh: c.refresh,
      child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(20), children: [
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
        if (c.loading && c.orders.isEmpty)
          for (var i = 0; i < 4; i++) const Padding(padding: EdgeInsets.only(bottom: 10), child: SizedBox(height: 72, child: Skel()))
        else if (c.error != null && c.orders.isEmpty)
          SizedBox(height: 280, child: RetryState(c.error!, c.refresh))
        else if (list.isEmpty)
          const SizedBox(height: 280, child: EmptyState(Icons.receipt_long_outlined, 'Tidak ada transaksi'))
        else
          for (final o in list) ServerOrderTile(o),
      ]),
    );
  }
}
