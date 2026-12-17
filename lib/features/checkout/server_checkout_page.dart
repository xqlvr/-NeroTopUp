import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nerofy/core/errors.dart';
import 'package:nerofy/core/format.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/state/providers.dart';

class ServerCheckoutPage extends ConsumerStatefulWidget {
  const ServerCheckoutPage(this.id, {super.key});

  final String id;

  @override
  ConsumerState<ServerCheckoutPage> createState() => _ServerCheckoutState();
}

class _ServerCheckoutState extends ConsumerState<ServerCheckoutPage> {
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final c = ref.read(ordersProvider);
    if (c.byId(widget.id) != null) return;
    try {
      await c.fetch(widget.id);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = ref.watch(ordersProvider).byId(widget.id);
    if (o == null) {
      return Pg(
        'Checkout',
        _error != null
            ? RetryState(_error!, () {
                setState(() => _error = null);
                _load();
              })
            : const Center(child: CircularProgressIndicator()),
      );
    }
    return Pg(
      'Checkout',
      ListView(padding: const EdgeInsets.all(20), children: [
        Box(
          child: Column(children: [
            KV('ID Pesanan', o.id),
            KV('Game', o.gameName),
            KV('Item', o.productName),
            KV('ID Pemain', o.targetServerId == null ? o.targetUserId : '${o.targetUserId} (${o.targetServerId})'),
            const Divider(),
            KV('Harga', rp(o.price)),
            const KV('Biaya admin', 'Sesuai metode bayar'),
          ]),
        ),
        gap(14),
        if (o.sandbox) const SandboxBanner(),
      ]),
      bottom: Btn(o.isPending ? 'Pilih Metode Pembayaran' : 'Lihat Detail Pesanan', () => context.push(o.isPending ? '/method/${o.id}' : '/order/${o.id}')),
    );
  }
}
