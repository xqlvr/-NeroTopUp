import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AuthTokens {
  const AuthTokens({required this.access, required this.refresh, this.accessExpiresAt, this.refreshExpiresAt});

  final String access;
  final String refresh;
  final DateTime? accessExpiresAt;
  final DateTime? refreshExpiresAt;

  factory AuthTokens.fromJson(Map<String, dynamic> j) => AuthTokens(
        access: j['access_token'] as String,
        refresh: j['refresh_token'] as String,
        accessExpiresAt: DateTime.tryParse((j['access_expires_at'] ?? '') as String),
        refreshExpiresAt: DateTime.tryParse((j['refresh_expires_at'] ?? '') as String),
      );

  Map<String, dynamic> toJson() => {
        'access_token': access,
        'refresh_token': refresh,
        'access_expires_at': accessExpiresAt?.toIso8601String(),
        'refresh_expires_at': refreshExpiresAt?.toIso8601String(),
      };
}

abstract class TokenStore {
  Future<AuthTokens?> read();
  Future<void> write(AuthTokens tokens);
  Future<void> clear();
}

/// Untuk tes.
class MemoryTokenStore implements TokenStore {
  MemoryTokenStore([this._tokens]);
  AuthTokens? _tokens;

  @override
  Future<AuthTokens?> read() async => _tokens;
  @override
  Future<void> write(AuthTokens tokens) async => _tokens = tokens;
  @override
  Future<void> clear() async => _tokens = null;
}

/// Token disimpan di Android Keystore (EncryptedSharedPreferences), bukan SharedPreferences biasa.
class SecureTokenStore implements TokenStore {
  SecureTokenStore([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage(aOptions: AndroidOptions(encryptedSharedPreferences: true));

  static const _key = 'nerofy.tokens';
  final FlutterSecureStorage _storage;

  @override
  Future<AuthTokens?> read() async {
    final raw = await _storage.read(key: _key);
    if (raw == null) return null;
    try {
      return AuthTokens.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      await _storage.delete(key: _key); // data rusak: anggap belum masuk
      return null;
    }
  }

  @override
  Future<void> write(AuthTokens tokens) => _storage.write(key: _key, value: jsonEncode(tokens.toJson()));

  @override
  Future<void> clear() => _storage.delete(key: _key);
}
