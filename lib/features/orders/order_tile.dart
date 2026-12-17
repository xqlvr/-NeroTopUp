import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:nerofy/core/format.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/domain/models.dart';

class OrderTile extends StatelessWidget {
  final Order o;
  const OrderTile(this.o, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Box(
          onTap: () => context.push('/order/${o.id}'),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(o.gameName, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text('${o.item} • ${rp(o.total)}', style: const TextStyle(color: kSub, fontSize: 13)),
                Text(fmt(o.createdAt), style: const TextStyle(color: kSub, fontSize: 12)),
              ]),
            ),
            StatusChip(o.status),
          ]),
        ),
      );
}
