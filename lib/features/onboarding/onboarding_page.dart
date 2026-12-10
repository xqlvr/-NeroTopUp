import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/state/providers.dart';

class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});
  @override
  ConsumerState<OnboardingPage> createState() => _OnbState();
}

class _OnbState extends ConsumerState<OnboardingPage> {
  final pc = PageController();
  int i = 0;
  static const items = [
    [Icons.sports_esports_outlined, 'Pilih Game Favorit', 'Jelajahi katalog game dengan nominal top up yang jelas.'],
    [Icons.account_balance_wallet_outlined, 'Bayar dengan Simulasi', 'QRIS, transfer bank, dan e-wallet. Semuanya DEMO, tanpa uang nyata.'],
    [Icons.receipt_long_outlined, 'Pantau Pesanan', 'Riwayat transaksi tersimpan di perangkat Anda.'],
  ];
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: PageView(
                controller: pc,
                onPageChanged: (v) => setState(() => i = v),
                children: [
                  for (final it in items)
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Container(
                          width: 120, height: 120,
                          decoration: BoxDecoration(color: kBg2, borderRadius: BorderRadius.circular(32)),
                          child: Icon(it[0] as IconData, size: 56, color: kAccent),
                        ),
                        gap(28),
                        Text(it[1] as String, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                        gap(10),
                        Text(it[2] as String, textAlign: TextAlign.center, style: const TextStyle(color: kSub, height: 1.4)),
                      ]),
                    ),
                ],
              ),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var k = 0; k < items.length; k++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.all(4), width: k == i ? 22 : 8, height: 8,
                  decoration: BoxDecoration(color: k == i ? kAccent : kBorder, borderRadius: BorderRadius.circular(8)),
                ),
            ]),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Btn(i == items.length - 1 ? 'Mulai' : 'Lanjut', () {
                if (i == items.length - 1) {
                  ref.read(appProvider).finishOnboarding();
                  context.go('/login');
                } else {
                  pc.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
                }
              }),
            ),
          ]),
        ),
      );
}
