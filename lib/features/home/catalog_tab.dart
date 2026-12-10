import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/demo/demo_state.dart';
import 'package:nerofy/features/home/game_card.dart';

class CatalogTab extends ConsumerStatefulWidget {
  const CatalogTab({super.key});
  @override
  ConsumerState<CatalogTab> createState() => _CatState();
}

class _CatState extends ConsumerState<CatalogTab> {
  String cat = 'Semua', q = '';
  @override
  Widget build(BuildContext context) {
    final a = ref.watch(appProvider);
    final cats = ['Semua', ...{for (final g in a.games) g.category}];
    final list = a.games.where((g) => (cat == 'Semua' || g.category == cat) && g.name.toLowerCase().contains(q.toLowerCase())).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Katalog Game (${a.games.length})', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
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
            for (final c in cats)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(label: Text(c), selected: c == cat, onSelected: (_) => setState(() => cat = c)),
              ),
          ]),
        ),
        gap(12),
        Expanded(
          child: list.isEmpty
              ? const EmptyState(Icons.search_off, 'Game tidak ditemukan')
              : GridView.builder(gridDelegate: kGameGrid, itemCount: list.length, itemBuilder: (c, i) => GameCard(list[i])),
        ),
      ]),
    );
  }
}
