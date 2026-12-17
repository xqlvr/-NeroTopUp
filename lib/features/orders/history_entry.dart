import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nerofy/features/orders/history_tab.dart';
import 'package:nerofy/features/orders/server_history_tab.dart';
import 'package:nerofy/state/providers.dart';

/// Tab riwayat: lokal (DEMO) atau dari server.
class HistoryEntry extends ConsumerWidget {
  const HistoryEntry({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref.watch(configProvider).demo ? const HistoryTab() : const ServerHistoryTab();
}
