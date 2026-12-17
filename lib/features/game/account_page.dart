import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nerofy/core/errors.dart';
import 'package:nerofy/core/format.dart';
import 'package:nerofy/core/idempotency.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/domain/models.dart';
import 'package:nerofy/state/providers.dart';

class AccountPage extends ConsumerStatefulWidget {
  final String id, pid;
  const AccountPage(this.id, this.pid, {super.key});
  @override
  ConsumerState<AccountPage> createState() => _AccState();
}

class _AccState extends ConsumerState<AccountPage> {
  final f = GlobalKey<FormState>();
  final uid = TextEditingController(), sid = TextEditingController();
  String _key = newIdempotencyKey();
  bool _busy = false;

  @override
  void dispose() {
    uid.dispose();
    sid.dispose();
    super.dispose();
  }

  /// Mode server: pesanan dibuat di server (harga dan biaya dihitung di sana). Kunci idempotensi dipertahankan saat
  /// jaringan gagal supaya percobaan ulang tidak membuat pesanan ganda; galat lain memulai percobaan baru.
  Future<void> _createServer(Game g, Product prod) async {
    if (!f.currentState!.validate()) return;
    if (ref.read(catalogProvider).offline) {
      toast(context, 'Tidak bisa memesan saat offline. Sambungkan internet lalu coba lagi.');
      return;
    }
    setState(() => _busy = true);
    try {
      final o = await ref.read(ordersProvider).createOrder(
            sku: prod.id,
            targetUserId: uid.text.trim(),
            targetServerId: g.needsServer ? sid.text.trim() : null,
            idempotencyKey: _key,
          );
      if (!mounted) return;
      context.pushReplacement('/checkout/${o.id}');
    } catch (e) {
      if (!(e is ApiException && e.isTransient)) _key = newIdempotencyKey();
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final a = ref.watch(appProvider);
    final demo = ref.watch(configProvider).demo;
    final g = a.game(widget.id);
    Product? p;
    if (g != null) {
      for (final x in g.products) {
        if (x.id == widget.pid) p = x;
      }
    }
    if (g == null || p == null) return const Pg('Data Akun', EmptyState(Icons.error_outline, 'Produk tidak ditemukan'));
    final prod = p;

    void createDemo() {
      if (!f.currentState!.validate()) return;
      if (prod.first && a.claimed(g.id, uid.text.trim(), prod.id)) {
        toast(context, 'Bonus top up pertama untuk ID ini sudah diklaim (simulasi)');
        return;
      }
      final o = a.createOrder(g, prod, uid.text.trim(), sid.text.trim());
      context.pushReplacement('/checkout/${o.id}');
    }

    return Pg(
      'Data Akun',
      ListView(padding: const EdgeInsets.all(20), children: [
        Box(child: Row(children: [Expanded(child: Text('${g.name} • ${prod.label}', style: const TextStyle(fontWeight: FontWeight.w600))), Text(rp(prod.price))])),
        gap(16),
        Form(
          key: f,
          child: Column(children: [
            Field(uid, g.idLabel, v: (s) => g.idRegex.hasMatch((s ?? '').trim()) ? null : 'Format ${g.idLabel} tidak valid'),
            if (g.needsServer) Field(sid, 'Server / Zone ID', v: (s) => RegExp(r'^[A-Za-z0-9]{1,10}$').hasMatch((s ?? '').trim()) ? null : 'Server ID tidak valid'),
          ]),
        ),
        const DemoBanner(text: 'DEMO: ID tidak diverifikasi ke server game.'),
        if (!demo) const SandboxBanner(),
      ]),
      bottom: Btn(
        demo ? 'Buat Pesanan' : (_busy ? 'Memproses...' : 'Lanjut ke Pembayaran'),
        _busy ? null : (demo ? createDemo : () => _createServer(g, prod)),
      ),
    );
  }
}
