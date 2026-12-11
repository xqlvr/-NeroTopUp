import 'package:nerofy/core/api/token_store.dart';
import 'package:nerofy/core/errors.dart';

/// Antrean refresh: banyak permintaan yang kena 401 secara bersamaan hanya memicu SATU panggilan refresh.
/// (Refresh token berputar di server; refresh paralel dengan token yang sama akan merepotkan.)
class RefreshCoordinator {
  RefreshCoordinator({required this.store, required this.refresh, required this.onExpired});

  final TokenStore store;
  final Future<AuthTokens> Function(String refreshToken) refresh;
  final void Function() onExpired;

  Future<bool>? _inflight;

  /// Dipanggil setelah sebuah permintaan memakai [usedAccess] dan mendapat 401.
  /// true = ada access token baru di store, permintaan boleh diulang. false = sesi berakhir.
  Future<bool> refreshAfter401(String usedAccess) async {
    final current = await store.read();
    if (current == null) return false;
    if (current.access != usedAccess) return true; // sudah diperbarui oleh permintaan lain
    return _inflight ??= _run(current.refresh).whenComplete(() => _inflight = null);
  }

  Future<bool> _run(String refreshToken) async {
    try {
      final tokens = await refresh(refreshToken);
      await store.write(tokens);
      return true;
    } on ApiException catch (e) {
      if (e.isTransient) rethrow; // jaringan/server: token dipertahankan, coba lagi nanti
      await store.clear(); // refresh_invalid / refresh_reused: sesi benar-benar berakhir
      onExpired();
      return false;
    }
  }
}
