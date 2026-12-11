import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Kontrak penyimpanan token autentikasi yang terisolasi dan mudah diuji
/// (Week 15: OWASP M1 & M9).
///
/// Memisahkan akses secure storage ke belakang antarmuka agar:
/// 1. Kredensial tidak tersebar di seluruh kode atau tersimpan di SharedPreferences.
/// 2. Siklus hidup token (save, read, revoke/clear saat logout) dapat diuji
///    secara deterministik menggunakan [FakeTokenStore].
abstract interface class TokenStore {
  Future<void> save(String accessToken, String refreshToken);
  Future<String?> readAccess();
  Future<String?> readRefresh();
  Future<bool> hasValidSession();
  Future<void> clear();
}

/// Implementasi produksi berbasis [FlutterSecureStorage] (Android Keystore
/// AES-GCM + RSA-OAEP pada v11.2.0 / iOS Keychain).
///
/// Catatan versi paket: pada `flutter_secure_storage` v11.2.0, parameter
/// `encryptedSharedPreferences` telah dihapus dan digantikan enkripsi bawaan
/// `RSA_ECB_OAEPwithSHA_256andMGF1Padding` + `AES_GCM_NoPadding` dengan
/// `migrateWithBackup: false`.
class SecureTokenStore implements TokenStore {
  SecureTokenStore([FlutterSecureStorage? storage])
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(
              resetOnError: true,
              migrateWithBackup: false,
            ),
          );

  final FlutterSecureStorage _storage;

  static const _accessKey = 'access_token';
  static const _refreshKey = 'refresh_token';

  @override
  Future<void> save(String accessToken, String refreshToken) async {
    final trimmedAccess = accessToken.trim();
    final trimmedRefresh = refreshToken.trim();
    if (trimmedAccess.isEmpty || trimmedRefresh.isEmpty) {
      throw ArgumentError('Access token dan refresh token tidak boleh kosong.');
    }
    await _storage.write(key: _accessKey, value: trimmedAccess);
    await _storage.write(key: _refreshKey, value: trimmedRefresh);
  }

  @override
  Future<String?> readAccess() => _storage.read(key: _accessKey);

  @override
  Future<String?> readRefresh() => _storage.read(key: _refreshKey);

  @override
  Future<bool> hasValidSession() async {
    final access = await readAccess();
    final refresh = await readRefresh();
    return access != null &&
        access.isNotEmpty &&
        refresh != null &&
        refresh.isNotEmpty;
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: _accessKey);
    await _storage.delete(key: _refreshKey);
  }
}

/// Implementasi palsu (in-memory) untuk unit test & uji negatif siklus hidup token.
class FakeTokenStore implements TokenStore {
  String? _access;
  String? _refresh;

  @override
  Future<void> save(String accessToken, String refreshToken) async {
    final trimmedAccess = accessToken.trim();
    final trimmedRefresh = refreshToken.trim();
    if (trimmedAccess.isEmpty || trimmedRefresh.isEmpty) {
      throw ArgumentError('Access token dan refresh token tidak boleh kosong.');
    }
    _access = trimmedAccess;
    _refresh = trimmedRefresh;
  }

  @override
  Future<String?> readAccess() async => _access;

  @override
  Future<String?> readRefresh() async => _refresh;

  @override
  Future<bool> hasValidSession() async =>
      _access != null &&
      _access!.isNotEmpty &&
      _refresh != null &&
      _refresh!.isNotEmpty;

  @override
  Future<void> clear() async {
    _access = null;
    _refresh = null;
  }
}

/// Riverpod provider global untuk [TokenStore].
final tokenStoreProvider = Provider<TokenStore>((ref) => SecureTokenStore());
