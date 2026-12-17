/// Galat dari backend ({"error":{"code","message",...}}) atau jaringan (code == 'network').
class ApiException implements Exception {
  const ApiException(this.code, this.message, {this.status, this.retryAfter, this.fields});

  final String code;
  final String message;
  final int? status;
  final int? retryAfter;
  final Map<String, dynamic>? fields;

  bool get isNetwork => code == 'network';

  /// Jaringan putus atau server bermasalah: layak dicoba lagi / memakai cache.
  bool get isTransient => isNetwork || (status ?? 0) >= 500;

  @override
  String toString() => 'ApiException($code, status: $status)';
}

String friendlyError(Object e) {
  if (e is ApiException) {
    switch (e.code) {
      case 'network':
        return 'Tidak bisa terhubung ke server. Periksa koneksi Anda.';
      case 'rate_limited':
        return e.retryAfter != null ? 'Terlalu banyak percobaan. Coba lagi dalam ${e.retryAfter} detik.' : e.message;
      default:
        return e.message;
    }
  }
  return 'Terjadi kesalahan. Coba lagi.';
}
