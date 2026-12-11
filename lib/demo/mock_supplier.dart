import 'dart:math';
import 'package:nerofy/domain/models.dart';

class SupplierResult {
  final String ref, status, note;
  const SupplierResult(this.ref, this.status, this.note);
}

/// Supplier tiruan. Tidak ada request jaringan. Semua hasil adalah SIMULASI (DEMO).
class MockSupplierService {
  final _rnd = Random();
  /// Katalog kini datang dari CatalogRepository; supplier tiruan tidak punya katalog sendiri.
  Future<List<Game>> getProducts() async => const [];
  Future<int> getBalance() async => 25000000;
  Future<SupplierResult> submitOrder(Order o) async {
    await Future.delayed(const Duration(milliseconds: 1200));
    final ref = 'DEMO-SUP-${1000 + _rnd.nextInt(9000)}';
    final r = _rnd.nextInt(10);
    if (r < 6) return SupplierResult(ref, 'success', 'Simulasi sukses (DEMO)');
    if (r < 8) return SupplierResult(ref, 'processing', 'Simulasi: supplier sedang memproses (DEMO)');
    if (r == 8) return SupplierResult(ref, 'failed', 'Simulasi: supplier gagal (DEMO)');
    return SupplierResult(ref, 'processing', 'Simulasi: timeout supplier, cek status (DEMO)');
  }

  Future<SupplierResult> checkTransactionStatus(String ref) async {
    await Future.delayed(const Duration(milliseconds: 600));
    return SupplierResult(ref, 'success', 'Simulasi sukses (DEMO)');
  }
}

