import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nerofy/core/ui.dart';

class SuccessPage extends ConsumerWidget {
  final String id;
  const SuccessPage(this.id, {super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Pg(
        '',
        Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.check_circle, size: 88, color: kOk),
            gap(16),
            const Text('Pembayaran Berhasil (DEMO)', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            gap(8),
            Text(id, style: const TextStyle(color: kSub)),
            gap(32),
            Btn('Proses Pesanan', () => context.pushReplacement('/processing/$id')),
            gap(10),
            Btn('Lihat Detail', () => context.go('/order/$id'), secondary: true),
          ]),
        ),
        back: false,
      );
}
