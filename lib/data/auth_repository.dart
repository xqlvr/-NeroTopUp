import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nerofy/core/api/api_client.dart';
import 'package:nerofy/core/api/token_store.dart';
import 'package:nerofy/core/errors.dart';
import 'package:nerofy/domain/session_user.dart';

abstract class AuthRepository {
  /// Meminta kode OTP ke email.
  Future<void> requestOtp(String email);

  /// Memverifikasi kode. Login pertama wajib [name]; bila belum diisi, melempar ApiException('name_required').
  Future<SessionUser> verifyOtp({required String email, required String code, String? name});

  /// Memulihkan sesi dari token tersimpan. null = belum masuk / sesi sudah tidak berlaku.
  Future<SessionUser?> restore();

  Future<void> logout();
}

class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository({required this.api, required this.store, required this.prefs});

  final ApiClient api;
  final TokenStore store;
  final SharedPreferences prefs;

  static const _userKey = 'session_user';

  @override
  Future<void> requestOtp(String email) async {
    await api.request('POST', '/auth/otp/request', data: {'email': email.trim()}, auth: false);
  }

  @override
  Future<SessionUser> verifyOtp({required String email, required String code, String? name}) async {
    final res = await api.request(
      'POST',
      '/auth/otp/verify',
      auth: false,
      data: {
        'email': email.trim(),
        'code': code.trim(),
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
        'device_name': 'Nerofy Android',
      },
    );
    final body = res.data as Map<String, dynamic>;
    await store.write(AuthTokens.fromJson(body['tokens'] as Map<String, dynamic>));
    final user = SessionUser.fromJson(body['user'] as Map<String, dynamic>);
    await prefs.setString(_userKey, jsonEncode(user.toJson()));
    return user;
  }

  @override
  Future<SessionUser?> restore() async {
    if (await store.read() == null) return null;
    try {
      final res = await api.request('GET', '/me');
      final user = SessionUser.fromJson((res.data as Map<String, dynamic>)['user'] as Map<String, dynamic>);
      await prefs.setString(_userKey, jsonEncode(user.toJson()));
      return user;
    } on ApiException catch (e) {
      if (e.isTransient) {
        // Offline: tetap masuk dengan profil tersimpan; token dipertahankan.
        final raw = prefs.getString(_userKey);
        return raw == null ? null : SessionUser.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      }
      await _clear();
      return null;
    }
  }

  @override
  Future<void> logout() async {
    try {
      await api.request('POST', '/auth/logout');
    } catch (_) {
      // gagal menghubungi server tidak boleh menahan pengguna keluar
    }
    await _clear();
  }

  Future<void> _clear() async {
    await store.clear();
    await prefs.remove(_userKey);
  }
}

/// Mode DEMO: tanpa jaringan. Kode OTP selalu 123456. Akun demo: user@nerofy.demo, admin@nerofy.demo.
class DemoAuthRepository implements AuthRepository {
  DemoAuthRepository(this.prefs);

  final SharedPreferences prefs;

  static const demoCode = '123456';
  static const adminEmail = 'admin@nerofy.demo';
  static const _seedNames = {'user@nerofy.demo': 'Pengguna Demo', adminEmail: 'Admin Demo'};

  Map<String, String> _users() =>
      (jsonDecode(prefs.getString('demo_users') ?? '{}') as Map<String, dynamic>).map((k, v) => MapEntry(k, v as String));

  @override
  Future<void> requestOtp(String email) async {
    if (!email.contains('@')) {
      throw const ApiException('validation_error', 'Email tidak valid.', status: 422);
    }
  }

  @override
  Future<SessionUser> verifyOtp({required String email, required String code, String? name}) async {
    final e = email.trim().toLowerCase();
    if (code.trim() != demoCode) {
      throw const ApiException('otp_invalid', 'Kode salah. Mode DEMO: gunakan 123456.', status: 422);
    }
    final users = _users();
    var display = _seedNames[e] ?? users[e];
    if (display == null) {
      if (name == null || name.trim().length < 2) {
        throw const ApiException('name_required', 'Login pertama: nama wajib diisi.', status: 422);
      }
      display = name.trim();
      users[e] = display;
      await prefs.setString('demo_users', jsonEncode(users));
    }
    final user = SessionUser(email: e, name: display, role: e == adminEmail ? 'admin' : 'customer');
    await prefs.setString('demo_session', jsonEncode(user.toJson()));
    return user;
  }

  @override
  Future<SessionUser?> restore() async {
    final raw = prefs.getString('demo_session');
    return raw == null ? null : SessionUser.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  @override
  Future<void> logout() async {
    await prefs.remove('demo_session');
  }
}
