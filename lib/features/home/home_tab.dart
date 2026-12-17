import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/features/home/game_card.dart';
import 'package:nerofy/features/orders/order_tile.dart';
import 'package:nerofy/features/orders/server_order_tile.dart';
import 'package:nerofy/state/providers.dart';

class HomeTab extends ConsumerWidget {
  const HomeTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(appProvider);
    final demo = ref.watch(configProvider).demo;
    final cat = ref.watch(catalogProvider);
    final loading = cat.loading && cat.games.isEmpty;
    final popular = cat.games.where((g) => g.popular).take(8).toList();
    return RefreshIndicator(
      onRefresh: () => cat.load(force: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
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
          if (cat.offline) ...[gap(10), const OfflineBanner()],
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
          else if (cat.games.isEmpty)
            SizedBox(height: 220, child: RetryState(cat.error ?? 'Katalog belum tersedia', () => cat.load(force: true)))
          else
            gameGrid(popular.isEmpty ? cat.games.take(8).toList() : popular),
          title('Transaksi Terbaru'),
          if (!demo)
            const ServerRecentOrders()
          else if (a.orders.isEmpty)
            const SizedBox(height: 160, child: EmptyState(Icons.receipt_long_outlined, 'Belum ada transaksi'))
          else
            for (final o in a.orders.take(3)) OrderTile(o),
        ],
      ),
    );
  }
}
