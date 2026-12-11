import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nerofy/core/format.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/state/providers.dart';

class GameDetailPage extends ConsumerStatefulWidget {
  final String id;
  const GameDetailPage(this.id, {super.key});

  @override
  ConsumerState<GameDetailPage> createState() => _GameDetailState();
}

class _GameDetailState extends ConsumerState<GameDetailPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(catalogProvider).ensureProducts(widget.id));
  }

  @override
  Widget build(BuildContext context) {
    final cat = ref.watch(catalogProvider);
    final g = cat.byId(widget.id);
    if (g == null) return const Pg('Game', EmptyState(Icons.error_outline, 'Game tidak ditemukan'));
    final err = cat.productsError(g.id);
    final ready = g.productsLoaded && g.products.isNotEmpty;
    return Pg(
      g.name,
      ListView(padding: const EdgeInsets.all(20), children: [
        ClipRRect(borderRadius: BorderRadius.circular(22), child: SizedBox(height: 180, child: GameArt(g, icon: 72, br: BorderRadius.zero))),
        gap(14),
        Row(children: [
          Chip(label: Text(g.category)),
          const SizedBox(width: 8),
          Chip(label: Text(g.active ? 'Aktif' : 'Nonaktif')),
        ]),
        Text(g.desc, style: const TextStyle(color: kSub, height: 1.4)),
        gap(12),
        const DemoBanner(),
        title('Nominal tersedia'),
        if (err != null)
          SizedBox(height: 220, child: RetryState(err, () => cat.ensureProducts(g.id)))
        else if (!g.productsLoaded)
          const SizedBox(height: 120, child: Skel())
        else ...[
          for (final p in g.products.take(6)) KV(p.label, rp(p.price)),
          if (g.products.length > 6)
            Text('dan ${g.products.length - 6} nominal & paket lainnya', style: const TextStyle(color: kSub, fontSize: 12)),
        ],
      ]),
      bottom: Btn('Pilih Nominal', (g.active && ready) ? () => context.push('/game/${g.id}/products') : null),
    );
  }
}
