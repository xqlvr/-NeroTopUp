import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/state/providers.dart';

class MethodPage extends ConsumerWidget {
  final String id;
  const MethodPage(this.id, {super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(appProvider);
    Widget tile(IconData i, String t, String sub, String m) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Box(
            onTap: () {
              a.setMethod(id, m);
              context.push('/pay/$id/$m');
            },
            child: Row(children: [
              Icon(i, color: kAccent),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: const TextStyle(fontWeight: FontWeight.w700)), Text(sub, style: const TextStyle(color: kSub, fontSize: 12))])),
              const Icon(Icons.chevron_right, color: kSub),
            ]),
          ),
        );
    return Pg(
      'Metode Pembayaran',
      ListView(padding: const EdgeInsets.all(20), children: [
        const DemoBanner(),
        gap(14),
        tile(Icons.qr_code_2, 'QRIS (DEMO)', 'Kode QR simulasi', 'qris'),
        tile(Icons.account_balance_outlined, 'Transfer Bank (DEMO)', 'Virtual account simulasi', 'bank'),
        tile(Icons.account_balance_wallet_outlined, 'E-Wallet (DEMO)', 'Dompet digital simulasi', 'ewallet'),
      ]),
    );
  }
}
