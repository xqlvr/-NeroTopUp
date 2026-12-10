import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/demo/demo_state.dart';

class NotificationsPage extends ConsumerWidget {
  const NotificationsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(appProvider);
    return Pg(
      'Notifikasi',
      a.notifs.isEmpty
          ? const EmptyState(Icons.notifications_none, 'Belum ada notifikasi')
          : ListView(padding: const EdgeInsets.all(20), children: [for (final n in a.notifs) Padding(padding: const EdgeInsets.only(bottom: 10), child: Box(child: Text(n, style: const TextStyle(fontSize: 13))))]),
      actions: [IconButton(onPressed: a.notifs.isEmpty ? null : a.clearNotifs, icon: const Icon(Icons.delete_outline))],
    );
  }
}
