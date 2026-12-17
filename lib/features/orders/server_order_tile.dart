import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nerofy/core/format.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/domain/server_order.dart';
import 'package:nerofy/state/providers.dart';

class ServerOrderTile extends StatelessWidget {
  const ServerOrderTile(this.o, {super.key});

  final ServerOrder o;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Box(
          onTap: () => context.push('/order/${o.id}'),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(o.gameName, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text('${o.productName} • ${rp(o.total)}', style: const TextStyle(color: kSub, fontSize: 13)),
                if (o.createdAt != null) Text(fmt(o.createdAt!), style: const TextStyle(color: kSub, fontSize: 12)),
              ]),
            ),
            StatusChip(o.status),
          ]),
        ),
      );
}

/// Tiga pesanan terakhir di beranda (mode server).
class ServerRecentOrders extends ConsumerStatefulWidget {
  const ServerRecentOrders({super.key});

  @override
  ConsumerState<ServerRecentOrders> createState() => _ServerRecentState();
}

class _ServerRecentState extends ConsumerState<ServerRecentOrders> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = ref.read(ordersProvider);
      if (c.orders.isEmpty && !c.loading) c.refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(ordersProvider);
    if (c.orders.isEmpty) {
      return SizedBox(
        height: 160,
        child: c.error != null ? RetryState(c.error!, c.refresh) : const EmptyState(Icons.receipt_long_outlined, 'Belum ada transaksi'),
      );
    }
    return Column(children: [for (final o in c.orders.take(3)) ServerOrderTile(o)]);
  }
}
