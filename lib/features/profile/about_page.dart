import 'package:flutter/material.dart';
import 'package:nerofy/core/ui.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});
  @override
  Widget build(BuildContext context) => Pg(
        'Tentang Nerofy',
        ListView(padding: const EdgeInsets.all(20), children: const [
          Center(child: Text('Nerofy', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800))),
          Center(child: Text('Versi 1.0.0 • com.nerofy.app', style: TextStyle(color: kSub))),
          SizedBox(height: 20),
          DemoBanner(text: 'Prototype interaktif gratis. Tanpa payment gateway, tanpa API supplier, tanpa transaksi finansial nyata. Nama game hanya contoh data demo; ilustrasi adalah placeholder orisinal.'),
        ]),
      );
}
