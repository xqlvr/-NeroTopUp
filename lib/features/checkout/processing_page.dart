import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/demo/demo_state.dart';

class ProcessingPage extends ConsumerStatefulWidget {
  final String id;
  const ProcessingPage(this.id, {super.key});
  @override
  ConsumerState<ProcessingPage> createState() => _ProcState();
}

class _ProcState extends ConsumerState<ProcessingPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(appProvider).process(widget.id));
  }

  @override
  Widget build(BuildContext context) {
    final a = ref.watch(appProvider);
    final o = a.order(widget.id);
    if (o == null) return const Pg('Proses', EmptyState(Icons.error_outline, 'Pesanan tidak ditemukan'));
    final busy = a.busyId == o.id;
    final done = o.status == 'success' || o.status == 'failed';
    return Pg(
      'Pemrosesan Pesanan',
      Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (busy) const CircularProgressIndicator() else Icon(o.status == 'success' ? Icons.check_circle : (o.status == 'failed' ? Icons.cancel : Icons.hourglass_top), size: 80, color: o.status == 'success' ? kOk : (o.status == 'failed' ? kErr : kAccent)),
          gap(16),
          StatusChip(o.status),
          gap(10),
          Text(busy ? 'Menghubungi supplier tiruan...' : o.note, textAlign: TextAlign.center, style: const TextStyle(color: kSub)),
          gap(6),
          const Text('Simulasi saja. Tidak ada item game nyata yang dikirim.', textAlign: TextAlign.center, style: TextStyle(color: kErr, fontSize: 12)),
          gap(28),
          if (o.status == 'processing' && !busy) ...[Btn('Cek Status', () => a.check(o.id)), gap(10)],
          if (done || o.status == 'processing') Btn('Lihat Detail', () => context.go('/order/${o.id}'), secondary: true),
        ]),
      ),
      back: false,
    );
  }
}
