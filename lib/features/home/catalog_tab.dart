import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/domain/models.dart';
import 'package:nerofy/features/home/game_card.dart';
import 'package:nerofy/state/catalog.dart';
import 'package:nerofy/state/providers.dart';

class CatalogTab extends ConsumerStatefulWidget {
  const CatalogTab({super.key});

  @override
  ConsumerState<CatalogTab> createState() => _CatState();
}

class _CatState extends ConsumerState<CatalogTab> {
  String cat = 'Semua', q = '';

  Widget _body(CatalogController c, List<Game> list) {
    if (c.loading && c.games.isEmpty) {
      return GridView.builder(gridDelegate: kGameGrid, itemCount: 6, itemBuilder: (context, i) => const Skel());
    }
    if (c.games.isEmpty) return RetryState(c.error ?? 'Katalog belum tersedia', () => c.load(force: true));
    if (list.isEmpty) return const EmptyState(Icons.search_off, 'Game tidak ditemukan');
    return RefreshIndicator(
      onRefresh: () => c.load(force: true),
      child: GridView.builder(gridDelegate: kGameGrid, itemCount: list.length, itemBuilder: (context, i) => GameCard(list[i])),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(catalogProvider);
    final cats = ['Semua', ...{for (final g in c.games) g.category}];
    final list = c.games.where((g) => (cat == 'Semua' || g.category == cat) && g.name.toLowerCase().contains(q.toLowerCase())).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Katalog Game (${c.games.length})', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        gap(12),
        TextField(
          onChanged: (v) => setState(() => q = v),
          decoration: InputDecoration(
            hintText: 'Cari game', prefixIcon: const Icon(Icons.search), filled: true, fillColor: kBg2,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
          ),
        ),
        gap(10),
        SizedBox(
          height: 40,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final name in cats)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(label: Text(name), selected: name == cat, onSelected: (_) => setState(() => cat = name)),
              ),
          ]),
        ),
        if (c.offline) ...[gap(10), const OfflineBanner()],
        gap(12),
        Expanded(child: _body(c, list)),
      ]),
    );
  }
}
