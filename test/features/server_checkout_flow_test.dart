import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nerofy/domain/models.dart';
import 'package:nerofy/domain/server_order.dart';
import 'package:nerofy/features/checkout/server_method_page.dart';
import 'package:nerofy/features/checkout/server_pay_page.dart';
import 'package:nerofy/features/game/account_page.dart';
import 'package:nerofy/features/orders/server_order_page.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../support/fake_order_repo.dart';
import '../support/order_fixtures.dart';
import '../support/test_deps.dart';

Widget _label(String t) => Scaffold(body: Text(t));

GoRouter _router(String initial) => GoRouter(initialLocation: initial, routes: [
      GoRoute(path: '/pay/:id/:m', builder: (c, s) => ServerPayPage(s.pathParameters['id']!)),
      GoRoute(path: '/method/:id', builder: (c, s) => ServerMethodPage(s.pathParameters['id']!)),
      GoRoute(path: '/order/:id', builder: (c, s) => ServerOrderPage(s.pathParameters['id']!)),
      GoRoute(path: '/account', builder: (c, s) => const AccountPage('g1', 'g1:c')),
      GoRoute(path: '/checkout/:id', builder: (c, s) => _label('CHECKOUT')),
    ]);

void main() {
  testWidgets('halaman bayar VA menampilkan nomor, total, hitung mundur, lalu pindah ke detail saat status berubah', (tester) async {
    final repo = FakeOrderRepo(order: ServerOrder.fromJson(orderJson(fee: 1000, payment: paymentJson())));
    final deps = await testDeps(orders: repo);
    await deps.orders.fetch('NRF-01TEST');

    await tester.pumpWidget(hostApp(deps, _router('/pay/NRF-01TEST/bca_va')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('881234567890'), findsOneWidget);
    expect(find.text('Rp23.000'), findsOneWidget);
    expect(find.textContaining('Bayar sebelum'), findsOneWidget);
    expect(find.textContaining('payments:simulate NRF-01TEST paid'), findsOneWidget); // petunjuk khusus mock
    expect(find.text('Ganti metode pembayaran'), findsOneWidget);

    repo.order = ServerOrder.fromJson(orderJson(status: 'success', fee: 1000, payment: paymentJson(status: 'paid')));
    await tester.pump(const Duration(seconds: 3)); // polling pertama berikutnya (2 detik)
    await tester.pump();
    await tester.pump();

    expect(find.text('Top up berhasil'), findsOneWidget); // sudah di halaman detail pesanan
    expect(find.textContaining('SANDBOX'), findsWidgets);
  });

  testWidgets('pembayaran QRIS menampilkan kode QR', (tester) async {
    final qris = {...paymentJson(channel: 'qris'), 'va_number': null, 'bank': null, 'qr_string': 'MOCK-QRIS|NRF-01TEST-1|23000'};
    final repo = FakeOrderRepo(order: ServerOrder.fromJson(orderJson(fee: 1000, payment: qris)));
    final deps = await testDeps(orders: repo);
    await deps.orders.fetch('NRF-01TEST');

    await tester.pumpWidget(hostApp(deps, _router('/pay/NRF-01TEST/qris')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(QrImageView), findsOneWidget);
    await tester.pumpWidget(const SizedBox()); // lepas halaman: hentikan timer polling dan hitung mundur
  });

  testWidgets('halaman metode menampilkan biaya per channel dan memulai pembayaran', (tester) async {
    final repo = FakeOrderRepo(
      order: ServerOrder.fromJson(orderJson()),
      channelList: const [
        PaymentChannel(code: 'bca_va', name: 'Virtual Account BCA', type: 'va', bank: 'BCA', fee: 1000, total: 23000),
        PaymentChannel(code: 'gopay', name: 'GoPay', type: 'ewallet', fee: 1000, total: 23000, expiryMinutes: 15),
      ],
    );
    final deps = await testDeps(orders: repo);

    final router = GoRouter(initialLocation: '/method/NRF-01TEST', routes: [
      GoRoute(path: '/method/:id', builder: (c, s) => ServerMethodPage(s.pathParameters['id']!)),
      GoRoute(path: '/pay/:id/:m', builder: (c, s) => _label('PAYPAGE ${s.pathParameters['m']}')),
    ]);
    await tester.pumpWidget(hostApp(deps, router));
    await tester.pumpAndSettle();

    expect(find.text('Virtual Account BCA'), findsOneWidget);
    expect(find.text('Biaya admin Rp1.000 • Total Rp23.000'), findsNWidgets(2));

    await tester.tap(find.text('GoPay'));
    await tester.pumpAndSettle();

    expect(repo.payCalls, ['gopay']);
    expect(find.text('PAYPAGE gopay'), findsOneWidget);
  });

  testWidgets('klik ulang setelah jaringan putus memakai kunci idempotensi yang sama (tidak ada pesanan ganda)', (tester) async {
    final game = Game(
      id: 'g1', name: 'G1', category: 'MOBA', desc: '', idLabel: 'ID', idRegex: RegExp('.*'), icon: Icons.home, color: Colors.blue,
      image: 'x', products: [Product('g1:c', '86 Diamonds', 22000)], productsLoaded: true,
    );
    final repo = FakeOrderRepo(order: ServerOrder.fromJson(orderJson()), failFirstCreate: true);
    final deps = await testDeps(orders: repo, catalog: FakeCatalogRepo([game]));
    await deps.catalog.load();

    await tester.pumpWidget(hostApp(deps, _router('/account')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '123456789');

    await tester.tap(find.text('Lanjut ke Pembayaran'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.textContaining('terhubung'), findsOneWidget);
    expect(find.text('CHECKOUT'), findsNothing);

    await tester.pump(const Duration(seconds: 6)); // snackbar hilang
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lanjut ke Pembayaran'));
    await tester.pumpAndSettle();

    expect(repo.createKeys.length, 2);
    expect(repo.createKeys[0], repo.createKeys[1]);
    expect(find.text('CHECKOUT'), findsOneWidget);
  });

  testWidgets('detail pesanan gagal menampilkan alasan dan ajakan pesan lagi', (tester) async {
    final repo = FakeOrderRepo(order: ServerOrder.fromJson({...orderJson(status: 'failed'), 'failure_reason': 'supplier_failed'}));
    final deps = await testDeps(orders: repo);
    await deps.orders.fetch('NRF-01TEST');

    await tester.pumpWidget(hostApp(deps, _router('/order/NRF-01TEST')));
    await tester.pumpAndSettle();

    expect(find.text('Pesanan gagal'), findsOneWidget);
    expect(find.textContaining('Pusat Bantuan'), findsOneWidget);
    expect(find.text('Pesan Lagi'), findsOneWidget);
  });

  testWidgets('detail pesanan pending menawarkan lanjut bayar dan berhenti memoll saat ditutup', (tester) async {
    final repo = FakeOrderRepo(order: ServerOrder.fromJson(orderJson(fee: 1000, payment: paymentJson())));
    final deps = await testDeps(orders: repo);
    await deps.orders.fetch('NRF-01TEST');

    await tester.pumpWidget(hostApp(deps, _router('/order/NRF-01TEST')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Menunggu pembayaran'), findsWidgets);
    expect(find.text('Lanjutkan Pembayaran'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
