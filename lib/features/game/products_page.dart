import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nerofy/core/format.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/state/providers.dart';

class ProductsPage extends ConsumerStatefulWidget {
  final String id;
  const ProductsPage(this.id, {super.key});

  @override
  ConsumerState<ProductsPage> createState() => _ProdState();
}

class _ProdState extends ConsumerState<ProductsPage> {
  String? sel;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(catalogProvider).ensureProducts(widget.id));
  }

  @override
  Widget build(BuildContext context) {
    final cat = ref.watch(catalogProvider);
    final g = cat.byId(widget.id);
    if (g == null) return const Pg('Nominal', EmptyState(Icons.error_outline, 'Game tidak ditemukan'));

    final err = cat.productsError(g.id);
    if (err != null) return Pg('Pilih Nominal', RetryState(err, () => cat.ensureProducts(g.id)));
    if (!g.productsLoaded) {
      return Pg(
        'Pilih Nominal',
        ListView(padding: const EdgeInsets.all(20), children: [
          for (var i = 0; i < 6; i++) const Padding(padding: EdgeInsets.only(bottom: 10), child: SizedBox(height: 56, child: Skel())),
        ]),
      );
    }
    if (g.products.isEmpty) return const Pg('Pilih Nominal', EmptyState(Icons.inventory_2_outlined, 'Belum ada nominal untuk game ini'));

    final kids = <Widget>[];
    String? last;
    for (final p in g.products) {
      if (p.group != last) {
        last = p.group;
        kids.add(title(p.group));
        if (p.first) {
          kids.add(const Padding(padding: EdgeInsets.only(bottom: 10), child: Text('Bonus hanya berlaku sekali per ID pemain (simulasi).', style: TextStyle(color: kSub, fontSize: 12))));
        }
      }
      kids.add(Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Box(
          color: sel == p.id ? kAccent.withOpacity(.08) : kBg2,
          border: sel == p.id,
          onTap: () => setState(() => sel = p.id),
          child: Row(children: [
            Icon(p.first ? Icons.redeem_outlined : (p.group == 'Pass & Membership' ? Icons.workspace_premium_outlined : Icons.diamond_outlined), color: g.color),
            const SizedBox(width: 12),
            Expanded(child: Text(p.label, style: const TextStyle(fontWeight: FontWeight.w600))),
            Text(rp(p.price), style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
        ),
      ));
    }
    return Pg(
      'Pilih Nominal',
      ListView(padding: const EdgeInsets.all(20), children: kids),
      bottom: Btn('Lanjut', sel == null ? null : () => context.push('/game/${g.id}/account?p=${Uri.encodeQueryComponent(sel!)}')),
    );
  }
}
