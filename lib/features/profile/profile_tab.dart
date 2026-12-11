import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/state/providers.dart';

class ProfileTab extends ConsumerWidget {
  const ProfileTab({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(appProvider);
    Widget tile(IconData i, String t, String route) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Box(onTap: () => context.push(route), child: Row(children: [Icon(i, color: kAccent), const SizedBox(width: 12), Expanded(child: Text(t)), const Icon(Icons.chevron_right, color: kSub)])),
        );
    return ListView(padding: const EdgeInsets.all(20), children: [
      const Text('Profil', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
      gap(16),
      Box(
        child: Row(children: [
          CircleAvatar(radius: 28, backgroundColor: kAccent, child: Text(a.name.isEmpty ? 'N' : a.name[0].toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 22))),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(a.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              Text(a.email, style: const TextStyle(color: kSub)),
            ]),
          ),
        ]),
      ),
      gap(16),
      tile(Icons.notifications_none, 'Notifikasi', '/notifications'),
      tile(Icons.settings_outlined, 'Pengaturan', '/settings'),
      tile(Icons.help_outline, 'Pusat Bantuan', '/help'),
      tile(Icons.info_outline, 'Tentang Nerofy', '/about'),
      if (a.isAdmin && ref.watch(configProvider).demo) tile(Icons.admin_panel_settings_outlined, 'Mode Admin (DEMO)', '/admin'),
      gap(6),
      Btn('Keluar', () {
        a.logout();
        context.go('/login');
      }, secondary: true),
    ]);
  }
}
