import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nerofy/data/auth_repository.dart';
import 'package:nerofy/domain/session_user.dart';

/// Status sesi pengguna. Router mendengarkan objek ini untuk mengalihkan ke /login saat sesi berakhir.
class SessionController extends ChangeNotifier {
  SessionController({required this.repo, required this.prefs});

  final AuthRepository repo;
  final SharedPreferences prefs;

  SessionUser? user;
  bool restored = false;

  bool get signedIn => user != null;
  bool get isAdmin => user?.role == 'admin';
  bool get onboarded => prefs.getBool('onboarded') ?? false;

  Future<void> restore() async {
    try {
      user = await repo.restore();
    } catch (_) {
      user = null;
    }
    restored = true;
    notifyListeners();
  }

  Future<void> requestOtp(String email) => repo.requestOtp(email);

  Future<void> verifyOtp(String email, String code, {String? name}) async {
    user = await repo.verifyOtp(email: email, code: code, name: name);
    restored = true;
    notifyListeners();
  }

  Future<void> logout() async {
    await repo.logout();
    user = null;
    notifyListeners();
  }

  /// Dipanggil ApiClient saat refresh token ditolak (dicabut / dipakai ulang).
  void onSessionExpired() {
    user = null;
    notifyListeners();
  }

  void finishOnboarding() {
    prefs.setBool('onboarded', true);
    notifyListeners();
  }
}
