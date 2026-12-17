import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nerofy/core/errors.dart';
import 'package:nerofy/core/format.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/domain/server_order.dart';
import 'package:nerofy/state/providers.dart';

class ServerMethodPage extends ConsumerStatefulWidget {
  const ServerMethodPage(this.id, {super.key});

  final String id;

  @override
  ConsumerState<ServerMethodPage> createState() => _ServerMethodState();
}

class _ServerMethodState extends ConsumerState<ServerMethodPage> {
  late Future<List<PaymentChannel>> _channels;
  String? _busyCode;

  @override
  void initState() {
    super.initState();
    _channels = ref.read(ordersProvider).channels(widget.id);
  }

  IconData _icon(String type) => switch (type) {
        'qris' => Icons.qr_code_2,
        'va' => Icons.account_balance_outlined,
        'ewallet' => Icons.account_balance_wallet_outlined,
        _ => Icons.storefront_outlined,
      };

  Future<void> _choose(PaymentChannel c) async {
    setState(() => _busyCode = c.code);
    try {
      await ref.read(ordersProvider).pay(widget.id, c.code);
      if (!mounted) return;
      context.pushReplacement('/pay/${widget.id}/${c.code}');
    } on ApiException catch (e) {
      if (!mounted) return;
      toast(context, friendlyError(e));
      if (e.code == 'order_expired' || e.code == 'order_not_payable') context.go('/order/${widget.id}');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _busyCode = null);
  }

  @override
  Widget build(BuildContext context) {
    final sandbox = ref.watch(ordersProvider).byId(widget.id)?.sandbox ?? true;
    return Pg(
      'Metode Pembayaran',
      FutureBuilder<List<PaymentChannel>>(
        future: _channels,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) {
            return RetryState(friendlyError(snap.error!), () => setState(() => _channels = ref.read(ordersProvider).channels(widget.id)));
          }
          final list = snap.data!;
          if (list.isEmpty) return const EmptyState(Icons.payments_outlined, 'Belum ada metode pembayaran');
          return ListView(padding: const EdgeInsets.all(20), children: [
            if (sandbox) ...[const SandboxBanner(), gap(14)],
            for (final c in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Box(
                  onTap: _busyCode == null ? () => _choose(c) : null,
                  child: Row(children: [
                    Icon(_icon(c.type), color: kAccent),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text('Biaya admin ${rp(c.fee)} • Total ${rp(c.total)}', style: const TextStyle(color: kSub, fontSize: 12)),
                      ]),
                    ),
                    if (_busyCode == c.code)
                      const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    else
                      const Icon(Icons.chevron_right, color: kSub),
                  ]),
                ),
              ),
          ]);
        },
      ),
    );
  }
}
