import 'dart:math';

/// Kunci idempotensi acak untuk satu percobaan checkout (8-64 karakter huruf/angka/-/_, sesuai backend).
/// Pakai ulang kunci yang sama saat mengulang permintaan yang sama, supaya tidak membuat pesanan ganda.
String newIdempotencyKey() {
  final r = Random.secure();
  final b = StringBuffer('nrf-');
  for (var i = 0; i < 16; i++) {
    b.write(r.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return b.toString();
}
