import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nerofy/core/format.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/domain/models.dart';
import 'package:nerofy/state/providers.dart';

class OrderDetailPage extends ConsumerWidget {
  final String id;
  const OrderDetailPage(this.id, {super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(appProvider);
    final o = a.order(id);
    if (o == null) return const Pg('Detail Pesanan', EmptyState(Icons.error_outline, 'Pesanan tidak ditemukan'));
    final steps = ['pending', 'paid', 'processing', o.status == 'failed' ? 'failed' : 'success'];
    return Pg(
      'Detail Pesanan',
      ListView(padding: const EdgeInsets.all(20), children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(o.id, style: const TextStyle(fontWeight: FontWeight.w700)), StatusChip(o.status)]),
        gap(12),
        Box(child: Column(children: [
          KV('Game', o.gameName), KV('Item', o.item),
          KV('ID Pemain', o.serverId.isEmpty ? o.userId : '${o.userId} (${o.serverId})'),
          KV('Metode', o.method.isEmpty ? '-' : o.method.toUpperCase()),
          KV('Total', rp(o.total)), KV('Dibuat', fmt(o.createdAt)), KV('Diperbarui', fmt(o.updatedAt)),
          KV('Ref. supplier (DEMO)', o.supplierRef.isEmpty ? '-' : o.supplierRef),
          if (o.note.isNotEmpty) KV('Catatan', o.note),
        ])),
        title('Status'),
        if (o.status == 'expired' || (o.status == 'failed' && o.supplierRef.isEmpty))
          Row(children: [StatusChip(o.status), const SizedBox(width: 8), const Text('Pembayaran tidak selesai', style: TextStyle(color: kSub))])
        else
          for (final s in steps) ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: Icon(steps.indexOf(o.status) >= steps.indexOf(s) ? Icons.check_circle : Icons.radio_button_unchecked, color: steps.indexOf(o.status) >= steps.indexOf(s) ? kOk : kSub), title: Text(statusLabel[s]!)),
        gap(8),
        const DemoBanner(),
      ]),
      bottom: o.status == 'pending'
          ? Btn('Bayar Sekarang', () => context.push('/method/${o.id}'))
          : o.status == 'paid'
              ? Btn('Proses Pesanan', () => context.push('/processing/${o.id}'))
              : o.status == 'processing'
                  ? Btn('Cek Status', () => a.check(o.id))
                  : null,
    );
  }
}
