import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/state/providers.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(appProvider);
    return Pg(
      'Pengaturan',
      ListView(padding: const EdgeInsets.all(20), children: [
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Notifikasi dalam aplikasi'), value: a.notifOn, onChanged: a.setNotif),
        const ListTile(contentPadding: EdgeInsets.zero, title: Text('Bahasa'), trailing: Text('Indonesia')),
        const ListTile(contentPadding: EdgeInsets.zero, title: Text('Mata uang'), trailing: Text('IDR')),
        const ListTile(contentPadding: EdgeInsets.zero, title: Text('Zona waktu'), trailing: Text('Asia/Jakarta')),
        ListTile(contentPadding: EdgeInsets.zero, title: const Text('Mode'), trailing: Text(ref.watch(configProvider).demo ? 'DEMO (lokal)' : 'Terhubung ke server')),
        gap(16),
        Btn('Reset Data Demo', () => showDialog<void>(
              context: context,
              builder: (c) => AlertDialog(
                title: const Text('Reset data demo?'),
                content: const Text('Semua pesanan, notifikasi, dan perubahan harga akan dihapus.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c), child: const Text('Batal')),
                  TextButton(onPressed: () { a.reset(); Navigator.pop(c); toast(context, 'Data demo direset'); }, child: const Text('Reset')),
                ],
              ),
            ), color: kErr),
      ]),
    );
  }
}
