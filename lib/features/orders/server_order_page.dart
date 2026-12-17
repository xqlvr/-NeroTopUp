import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nerofy/core/format.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/domain/server_order.dart';
import 'package:nerofy/state/order_poller.dart';
import 'package:nerofy/state/providers.dart';

class ServerOrderPage extends ConsumerStatefulWidget {
  const ServerOrderPage(this.id, {super.key});

  final String id;

  @override
  ConsumerState<ServerOrderPage> createState() => _ServerOrderState();
}

class _ServerOrderState extends ConsumerState<ServerOrderPage> with WidgetsBindingObserver {
  late final OrderPoller _poller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _poller = OrderPoller(fetch: () => ref.read(ordersProvider).fetch(widget.id));
    _poller.resume(); // berhenti sendiri begitu status akhir
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _poller.resume();
    } else {
      _poller.pause();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poller.stop();
    super.dispose();
  }

  String _reason(String? r) => switch (r) {
        'supplier_failed' => 'Top up gagal di penyedia. Hubungi Pusat Bantuan untuk pengembalian dana.',
        'payment_failed' => 'Pembayaran ditolak.',
        'first_topup_claimed' => 'Bonus top up pertama untuk ID ini sudah diklaim. Hubungi Pusat Bantuan untuk pengembalian dana.',
        _ => 'Pesanan tidak dapat diselesaikan.',
      };

  ({IconData icon, Color color, String title, String text}) _view(ServerOrder o) => switch (o.status) {
        'pending' => (icon: Icons.hourglass_top, color: kAccent, title: 'Menunggu pembayaran', text: 'Selesaikan pembayaran sebelum waktu habis.'),
        'paid' => (icon: Icons.hourglass_top, color: kAccent, title: 'Pembayaran diterima', text: 'Pesanan akan segera diproses.'),
        'processing' => (icon: Icons.sync, color: kAccent, title: 'Pesanan diproses', text: 'Top up sedang dikirim ke akun game Anda.'),
        'success' => (
            icon: Icons.check_circle,
            color: kOk,
            title: 'Top up berhasil',
            text: o.sandbox ? 'SANDBOX: tidak ada item game nyata yang dikirim.' : 'Item sudah masuk ke akun game Anda.'
          ),
        'failed' => (icon: Icons.cancel, color: kErr, title: 'Pesanan gagal', text: _reason(o.failureReason)),
        'expired' => (icon: Icons.timer_off_outlined, color: kSub, title: 'Pesanan kedaluwarsa', text: 'Batas waktu pembayaran habis. Buat pesanan baru.'),
        'refunded' => (icon: Icons.undo, color: kSub, title: 'Dana dikembalikan', text: 'Pembayaran untuk pesanan ini sudah dikembalikan.'),
        _ => (icon: Icons.help_outline, color: kSub, title: o.status, text: ''),
      };

  @override
  Widget build(BuildContext context) {
    final ctrl = ref.watch(ordersProvider);
    final o = ctrl.byId(widget.id);
    if (o == null) return const Pg('Detail Pesanan', Center(child: CircularProgressIndicator()));

    final v = _view(o);
    final pay = o.payment;
    Widget? bottom;
    if (o.isPending) {
      bottom = Btn('Lanjutkan Pembayaran', () => context.push(pay != null && pay.status == 'pending' ? '/pay/${o.id}/${pay.channel}' : '/method/${o.id}'));
    } else if (o.status == 'success') {
      bottom = Btn('Kembali ke Beranda', () => context.go('/home'));
    } else if (o.status == 'failed' || o.status == 'expired') {
      bottom = Btn('Pesan Lagi', () => context.go('/game/${o.gameSlug}'));
    }

    return Pg(
      'Detail Pesanan',
      RefreshIndicator(
        onRefresh: () async {
          try {
            await ref.read(ordersProvider).fetch(widget.id);
          } catch (_) {}
        },
        child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(20), children: [
          Center(child: Icon(v.icon, size: 72, color: v.color)),
          gap(10),
          Center(child: Text(v.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
          gap(4),
          Center(child: Text(v.text, textAlign: TextAlign.center, style: const TextStyle(color: kSub))),
          gap(8),
          Center(child: StatusChip(o.status)),
          gap(16),
          Box(
            child: Column(children: [
              KV('ID Pesanan', o.id),
              KV('Game', o.gameName),
              KV('Item', o.productName),
              KV('ID Pemain', o.targetServerId == null ? o.targetUserId : '${o.targetUserId} (${o.targetServerId})'),
              KV('Harga', rp(o.price)),
              KV('Biaya admin', rp(o.adminFee)),
              KV('Total', rp(o.total)),
              KV('Metode', o.channel ?? '-'),
              if (o.createdAt != null) KV('Dibuat', fmt(o.createdAt!)),
              if (o.paidAt != null) KV('Dibayar', fmt(o.paidAt!)),
            ]),
          ),
          gap(14),
          if (o.sandbox) const SandboxBanner(),
        ]),
      ),
      bottom: bottom,
    );
  }
}
