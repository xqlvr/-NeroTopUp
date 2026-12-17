import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:nerofy/core/countdown.dart';
import 'package:nerofy/core/format.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/domain/server_order.dart';
import 'package:nerofy/state/order_poller.dart';
import 'package:nerofy/state/providers.dart';

class ServerPayPage extends ConsumerStatefulWidget {
  const ServerPayPage(this.id, {super.key});

  final String id;

  @override
  ConsumerState<ServerPayPage> createState() => _ServerPayState();
}

class _ServerPayState extends ConsumerState<ServerPayPage> with WidgetsBindingObserver {
  late final OrderPoller _poller;
  bool _left = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _poller = OrderPoller(fetch: () => ref.read(ordersProvider).fetch(widget.id));
    _poller.resume(); // ambil status sekarang, lalu terus memoll sampai ada perubahan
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

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) toast(context, 'Disalin');
  }

  Future<void> _open(String url) async {
    try {
      final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      if (!ok && mounted) toast(context, 'Tidak bisa membuka aplikasi pembayaran.');
    } catch (_) {
      if (mounted) toast(context, 'Tidak bisa membuka aplikasi pembayaran.');
    }
  }

  Widget _instructions(PaymentInfo p) {
    if (p.qrString != null) {
      return Column(children: [
        Center(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kBorder), borderRadius: BorderRadius.circular(18)),
            child: QrImageView(data: p.qrString!, version: QrVersions.auto, size: 220),
          ),
        ),
        gap(8),
        const Text('Pindai dengan aplikasi e-wallet atau mobile banking Anda.', textAlign: TextAlign.center, style: TextStyle(color: kSub, fontSize: 12)),
      ]);
    }
    if (p.vaNumber != null) {
      final isVa = p.channel.endsWith('_va');
      return Box(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${isVa ? 'Virtual Account' : 'Kode pembayaran'} ${p.bank ?? ''}'.trim(), style: const TextStyle(color: kSub)),
          gap(6),
          Row(children: [
            Expanded(child: SelectableText(p.vaNumber!, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: 1))),
            IconButton(onPressed: () => _copy(p.vaNumber!), icon: const Icon(Icons.copy_outlined)),
          ]),
        ]),
      );
    }
    final url = p.deeplink ?? p.payUrl;
    if (url != null) return Btn('Buka aplikasi pembayaran', () => _open(url));
    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    final o = ref.watch(ordersProvider).byId(widget.id);
    if (o == null) return const Pg('Pembayaran', Center(child: CircularProgressIndicator()));

    if (!o.isPending) {
      // sudah dibayar / diproses / selesai / kedaluwarsa: tampilkan status lengkap
      if (!_left) {
        _left = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) context.go('/order/${o.id}');
        });
      }
      return const Pg('Pembayaran', Center(child: CircularProgressIndicator()), back: false);
    }

    final p = o.payment;
    if (p == null || p.status != 'pending') {
      return Pg(
        'Pembayaran',
        const EmptyState(Icons.payments_outlined, 'Belum ada pembayaran aktif untuk pesanan ini.'),
        bottom: Btn('Pilih Metode Pembayaran', () => context.pushReplacement('/method/${o.id}')),
      );
    }

    return Pg(
      'Pembayaran',
      ListView(padding: const EdgeInsets.all(20), children: [
        Center(child: Text(rp(p.amount), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800))),
        gap(4),
        if (p.expiresAt != null)
          Center(
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Text('Bayar sebelum ', style: TextStyle(color: kSub)),
              CountdownText(p.expiresAt!, style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
          ),
        gap(18),
        _instructions(p),
        gap(16),
        const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
          SizedBox(width: 8),
          Text('Menunggu pembayaran. Status diperbarui otomatis.', style: TextStyle(color: kSub, fontSize: 12)),
        ]),
        gap(16),
        if (o.sandbox) const SandboxBanner(),
        if (p.provider == 'mock') ...[
          gap(10),
          Box(
            child: SelectableText(
              'Mode uji (mock). Di komputer backend jalankan:\ndocker compose exec api php artisan payments:simulate ${o.id} paid',
              style: const TextStyle(fontSize: 12, color: kSub),
            ),
          ),
        ],
        gap(16),
        Btn('Ganti metode pembayaran', () => context.pushReplacement('/method/${o.id}'), secondary: true),
      ]),
    );
  }
}
