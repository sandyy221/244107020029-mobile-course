/// Konfigurasi lingkungan eksplisit per build (Week 15: Manajemen Konfigurasi).
///
/// Nilai yang diteruskan melalui `--dart-define` ikut terkompilasi ke binary
/// aplikasi dan BUKAN merupakan tempat menyimpan secret (API key, password,
/// atau token privat). Hanya gunakan untuk konfigurasi publik seperti base URL
/// atau nama environment.
class AppConfig {
  AppConfig._();

  /// Base URL API publik yang dapat diganti saat build melalui:
  /// `flutter build appbundle --release --dart-define=API_BASE_URL=https://api.example.ac.id`
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://jsonplaceholder.typicode.com',
  );

  /// Nama environment build (dev / staging / production).
  static const String environment = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'development',
  );

  /// Memastikan URL endpoint hanya menggunakan skema HTTPS yang valid.
  static bool isSecureHttpsUrl(String url) {
    final uri = Uri.tryParse(url);
    return uri != null &&
        uri.hasScheme &&
        uri.scheme.toLowerCase() == 'https' &&
        uri.host.isNotEmpty;
  }
}
