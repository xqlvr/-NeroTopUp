import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nerofy/core/format.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/demo/demo_state.dart';

class CheckoutPage extends ConsumerWidget {
  final String id;
  const CheckoutPage(this.id, {super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = ref.watch(appProvider).order(id);
    if (o == null) return const Pg('Checkout', EmptyState(Icons.error_outline, 'Pesanan tidak ditemukan'));
    return Pg(
      'Checkout',
      ListView(padding: const EdgeInsets.all(20), children: [
        Box(
          child: Column(children: [
            KV('ID Transaksi', o.id),
            KV('Game', o.gameName),
            KV('Item', o.item),
            KV('ID Pemain', o.serverId.isEmpty ? o.userId : '${o.userId} (${o.serverId})'),
            const Divider(),
            KV('Harga', rp(o.price)),
            KV('Biaya layanan', rp(o.fee)),
            KV('Total', rp(o.total)),
          ]),
        ),
        gap(14),
        const DemoBanner(),
      ]),
      bottom: Btn(o.status == 'pending' ? 'Pilih Metode Pembayaran' : 'Lihat Detail Pesanan',
          () => context.push(o.status == 'pending' ? '/method/${o.id}' : '/order/${o.id}')),
    );
  }
}
