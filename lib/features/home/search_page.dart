import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/features/home/game_card.dart';
import 'package:nerofy/state/providers.dart';

class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});
  @override
  ConsumerState<SearchPage> createState() => _SearchState();
}

class _SearchState extends ConsumerState<SearchPage> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    final a = ref.watch(appProvider);
    final r = a.games.where((g) => g.name.toLowerCase().contains(q.toLowerCase())).toList();
    return Pg(
      'Cari Game',
      Padding(
        padding: const EdgeInsets.all(20),
        child: Column(children: [
          TextField(
            autofocus: true,
            onChanged: (v) => setState(() => q = v),
            decoration: InputDecoration(
              hintText: 'Nama game', prefixIcon: const Icon(Icons.search), filled: true, fillColor: kBg2,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            ),
          ),
          gap(14),
          Expanded(
            child: r.isEmpty
                ? const EmptyState(Icons.search_off, 'Game tidak ditemukan')
                : GridView.builder(gridDelegate: kGameGrid, itemCount: r.length, itemBuilder: (c, i) => GameCard(r[i])),
          ),
        ]),
      ),
    );
  }
}
