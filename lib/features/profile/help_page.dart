import 'package:flutter/material.dart';
import 'package:nerofy/core/ui.dart';

class HelpPage extends StatelessWidget {
  const HelpPage({super.key});
  @override
  Widget build(BuildContext context) => Pg(
        'Pusat Bantuan',
        ListView(padding: const EdgeInsets.all(20), children: const [
          ExpansionTile(title: Text('Apakah top up ini nyata?'), children: [Padding(padding: EdgeInsets.all(14), child: Text('Tidak. Nerofy adalah prototype. Pembayaran dan top up hanya simulasi.'))]),
          ExpansionTile(title: Text('Bagaimana cara membuat pesanan?'), children: [Padding(padding: EdgeInsets.all(14), child: Text('Pilih game, nominal, isi ID, lalu pilih metode pembayaran simulasi.'))]),
          ExpansionTile(title: Text('Di mana data saya disimpan?'), children: [Padding(padding: EdgeInsets.all(14), child: Text('Hanya di perangkat Anda. Tidak ada server.'))]),
          ExpansionTile(title: Text('Cara mereset data?'), children: [Padding(padding: EdgeInsets.all(14), child: Text('Pengaturan > Reset Data Demo.'))]),
        ]),
      );
}
