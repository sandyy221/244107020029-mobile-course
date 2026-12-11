/// Utilitas sanitasi log & parameter telemetry (Week 14: Deployment & Monitoring).
///
/// Memastikan kredensial, token, alamat email, nomor telepon, URL privat,
/// dan isi formulir pengguna tidak pernah dikirim ke Firebase Crashlytics,
/// Firebase Analytics, maupun disalin ke layanan AI saat investigasi log.
class LogSanitizer {
  LogSanitizer._();

  static final RegExp _emailPattern = RegExp(
    r'[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}',
  );

  static final RegExp _bearerTokenPattern = RegExp(
    r'Bearer\s+[A-Za-z0-9\-._~+/]+=*',
    caseSensitive: false,
  );

  static final RegExp _jwtPattern = RegExp(
    r'eyJ[A-Za-z0-9_-]{8,}\.eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}',
  );

  static final RegExp _apiKeyPattern = RegExp(
    r'(AIza[0-9A-Za-z\-_]{20,}|sk-[A-Za-z0-9]{16,})',
  );

  static final RegExp _keyValueSecretPattern = RegExp(
    r'\b(password|passwd|pwd|secret|token|api[_-]?key|authorization|cookie)\s*[:=]\s*[^\s,;]+',
    caseSensitive: false,
  );

  static final RegExp _privateUrlPattern = RegExp(
    r'https?://(localhost|127\.0\.0\.1|10\.\d{1,3}\.\d{1,3}\.\d{1,3}|192\.168\.\d{1,3}\.\d{1,3}|172\.(1[6-9]|2\d|3[0-1])\.\d{1,3}\.\d{1,3})(:\d+)?[^\s]*',
    caseSensitive: false,
  );

  static final RegExp _phonePattern = RegExp(
    r'(?:\+62|62|0)8[1-9][0-9\- ]{7,12}\b',
  );

  /// Daftar kata kunci parameter yang dilarang dikirim ke Analytics/Crashlytics.
  static const Set<String> _blockedKeys = {
    'email',
    'password',
    'passwd',
    'token',
    'access_token',
    'refresh_token',
    'secret',
    'api_key',
    'apikey',
    'phone',
    'phone_number',
    'user_id',
    'userid',
    'uid',
    'note_title',
    'note_body',
    'body',
    'content',
    'message',
    'credential',
    'keystore',
  };

  /// Menyamarkan informasi sensitif dalam teks log atau stack trace.
  static String sanitizeText(String input) {
    var result = input;
    result = result.replaceAll(_jwtPattern, '[REDACTED_JWT]');
    result = result.replaceAll(_bearerTokenPattern, 'Bearer [REDACTED_TOKEN]');
    result = result.replaceAll(_apiKeyPattern, '[REDACTED_API_KEY]');
    result = result.replaceAllMapped(
      _keyValueSecretPattern,
      (match) => '${match.group(1)}=[REDACTED_SECRET]',
    );
    result = result.replaceAll(_privateUrlPattern, '[REDACTED_PRIVATE_URL]');
    result = result.replaceAll(_emailPattern, '[REDACTED_EMAIL]');
    result = result.replaceAll(_phonePattern, '[REDACTED_PHONE]');
    return result;
  }

  /// Menyaring dan menyamarkan parameter event Analytics agar hanya memuat
  /// metadata non-sensitif (tipe `String`, `num`, atau `bool` yang aman).
  static Map<String, Object> sanitizeParameters(
    Map<String, Object> parameters,
  ) {
    final sanitized = <String, Object>{};
    for (final entry in parameters.entries) {
      final normalizedKey = entry.key.trim().toLowerCase();
      if (_blockedKeys.contains(normalizedKey)) {
        continue;
      }

      final value = entry.value;
      if (value is String) {
        final cleaned = sanitizeText(value);
        sanitized[entry.key] = cleaned.length > 100
            ? cleaned.substring(0, 100)
            : cleaned;
      } else if (value is num) {
        sanitized[entry.key] = value;
      } else if (value is bool) {
        sanitized[entry.key] = value ? 'true' : 'false';
      } else {
        final cleaned = sanitizeText(value.toString());
        sanitized[entry.key] = cleaned.length > 100
            ? cleaned.substring(0, 100)
            : cleaned;
      }
    }
    return sanitized;
  }
}
