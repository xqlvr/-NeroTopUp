import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/features/home/game_card.dart';
import 'package:nerofy/features/orders/order_tile.dart';
import 'package:nerofy/state/providers.dart';

class HomeTab extends ConsumerStatefulWidget {
  const HomeTab({super.key});
  @override
  ConsumerState<HomeTab> createState() => _HomeState();
}

class _HomeState extends ConsumerState<HomeTab> {
  bool loading = true;
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) setState(() => loading = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final a = ref.watch(appProvider);
    return ListView(padding: const EdgeInsets.all(20), children: [
      Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Halo,', style: TextStyle(color: kSub)),
            Text(a.name.isEmpty ? 'Gamer' : a.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          ]),
        ),
        IconButton(onPressed: () => context.push('/notifications'), icon: const Icon(Icons.notifications_none)),
      ]),
      gap(14),
      const DemoBanner(),
      gap(14),
      Box(
        onTap: () => context.push('/search'),
        child: const Row(children: [Icon(Icons.search, color: kSub), SizedBox(width: 10), Text('Cari game', style: TextStyle(color: kSub))]),
      ),
      title('Game Populer'),
      if (loading)
        GridView.count(
          crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: .95,
          children: const [Skel(), Skel(), Skel(), Skel()],
        )
      else
        gameGrid(a.games.where((g) => g.popular).take(8).toList()),
      title('Transaksi Terbaru'),
      if (a.orders.isEmpty)
        const SizedBox(height: 160, child: EmptyState(Icons.receipt_long_outlined, 'Belum ada transaksi'))
      else
        for (final o in a.orders.take(3)) OrderTile(o),
    ]);
  }
}
