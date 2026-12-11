import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/domain/models.dart';

const kGameGrid = SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: .95);

class GameCard extends StatelessWidget {
  final Game g;
  const GameCard(this.g, {super.key});
  @override
  Widget build(BuildContext context) => Box(
        padding: EdgeInsets.zero,
        onTap: () => g.active ? context.push('/game/${g.id}') : toast(context, 'Game ini sedang nonaktif'),
        child: Opacity(
          opacity: g.active ? 1 : .45,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: SizedBox.expand(child: GameArt(g))),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(g.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(g.active ? g.category : 'Nonaktif', style: const TextStyle(color: kSub, fontSize: 12)),
              ]),
            ),
          ]),
        ),
      );
}

Widget gameGrid(List<Game> gs) => GridView.count(
      crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: .95,
      children: [for (final g in gs) GameCard(g)],
    );
