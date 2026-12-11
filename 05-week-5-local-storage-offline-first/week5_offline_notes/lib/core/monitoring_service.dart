import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'log_sanitizer.dart';

/// Jenis catatan telemetry yang terekam oleh [MonitoringService].
enum TelemetryRecordType { analyticsEvent, nonFatalError, fatalError }

/// Representasi satu catatan telemetry non-sensitif untuk audit & diagnostik.
class TelemetryRecord {
  const TelemetryRecord({
    required this.type,
    required this.name,
    required this.timestamp,
    required this.deliveredToFirebase,
    this.parameters = const {},
    this.reason,
  });

  final TelemetryRecordType type;
  final String name;
  final DateTime timestamp;
  final bool deliveredToFirebase;
  final Map<String, Object> parameters;
  final String? reason;
}

/// Kontrak layanan monitoring aplikasi (Crashlytics + Analytics).
abstract class MonitoringService {
  /// Menunjukkan apakah Firebase aktif dan terhubung pada perangkat/platform ini.
  bool get isFirebaseActive;

  /// Versi kandidat rilis yang sedang dipantau.
  String get appVersion;

  /// Riwayat catatan telemetry yang sudah disanitasi selama sesi berjalan.
  List<TelemetryRecord> get records;

  /// Menginisialisasi Firebase serta global error handler Crashlytics.
  Future<void> initialize();

  /// Mencatat event Analytics yang bersifat non-sensitif.
  Future<void> logEvent({
    required String name,
    Map<String, Object> parameters = const {},
  });

  /// Mencatat error non-fatal (misalnya kegagalan jaringan atau uji telemetry).
  Future<void> recordNonFatalError(
    Object error,
    StackTrace stackTrace, {
    String? reason,
  });

  /// Event standar Week 14 untuk mencatat pengiriman umpan balik beta.
  Future<void> logBetaFeedbackSent({
    required String screenName,
    String category = 'general',
  }) {
    return logEvent(
      name: 'beta_feedback_sent',
      parameters: {
        'screen_name': screenName,
        'feedback_category': category,
        'app_version': appVersion,
      },
    );
  }
}

/// Implementasi produksi/beta menggunakan Firebase Crashlytics & Analytics
/// dengan graceful fallback ketika aplikasi berjalan tanpa konfigurasi Firebase
/// (misalnya pada desktop Windows, unit test, atau sebelum `flutterfire configure`).
class FirebaseMonitoringService extends MonitoringService {
  FirebaseMonitoringService({
    this.appVersion = '1.2.0+3',
    this.maxLocalRecords = 50,
  });

  @override
  final String appVersion;

  final int maxLocalRecords;

  bool _isFirebaseActive = false;
  final List<TelemetryRecord> _records = [];

  @override
  bool get isFirebaseActive => _isFirebaseActive;

  @override
  List<TelemetryRecord> get records => List.unmodifiable(_records);

  bool get _isCrashlyticsSupportedPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  @override
  Future<void> initialize() async {
    if (kIsWeb ||
        defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux) {
      // Pada Windows/Linux atau Web tanpa firebase_options.dart,
      // aktifkan mode diagnostik lokal agar aplikasi tetap stabil.
      _isFirebaseActive = false;
      return;
    }

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _isFirebaseActive = true;

      if (_isCrashlyticsSupportedPlatform) {
        FlutterError.onError =
            FirebaseCrashlytics.instance.recordFlutterFatalError;
        PlatformDispatcher.instance.onError = (error, stack) {
          FirebaseCrashlytics.instance.recordError(
            LogSanitizer.sanitizeText(error.toString()),
            stack,
            fatal: true,
          );
          return true;
        };
      }
    } catch (error) {
      // Graceful fallback jika google-services.json / FirebaseOptions belum dipasang.
      _isFirebaseActive = false;
      debugPrint(
        '[MonitoringService] Firebase belum terkonfigurasi, '
        'menggunakan fallback lokal: '
        '${LogSanitizer.sanitizeText(error.toString())}',
      );
    }
  }

  @override
  Future<void> logEvent({
    required String name,
    Map<String, Object> parameters = const {},
  }) async {
    final sanitizedName = name.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '_');
    final sanitizedParams = LogSanitizer.sanitizeParameters(parameters);
    var delivered = false;

    if (_isFirebaseActive) {
      try {
        await FirebaseAnalytics.instance.logEvent(
          name: sanitizedName,
          parameters: sanitizedParams,
        );
        delivered = true;
      } catch (error) {
        debugPrint(
          '[MonitoringService] Gagal mengirim event ke Firebase Analytics: '
          '${LogSanitizer.sanitizeText(error.toString())}',
        );
      }
    }

    _appendRecord(
      TelemetryRecord(
        type: TelemetryRecordType.analyticsEvent,
        name: sanitizedName,
        timestamp: DateTime.now(),
        deliveredToFirebase: delivered,
        parameters: sanitizedParams,
      ),
    );
  }

  @override
  Future<void> recordNonFatalError(
    Object error,
    StackTrace stackTrace, {
    String? reason,
  }) async {
    final sanitizedError = LogSanitizer.sanitizeText(error.toString());
    final sanitizedReason = reason != null
        ? LogSanitizer.sanitizeText(reason)
        : null;
    var delivered = false;

    if (_isFirebaseActive && _isCrashlyticsSupportedPlatform) {
      try {
        await FirebaseCrashlytics.instance.recordError(
          sanitizedError,
          stackTrace,
          reason: sanitizedReason,
          fatal: false,
        );
        delivered = true;
      } catch (e) {
        debugPrint(
          '[MonitoringService] Gagal mengirim non-fatal error ke Crashlytics: '
          '${LogSanitizer.sanitizeText(e.toString())}',
        );
      }
    }

    _appendRecord(
      TelemetryRecord(
        type: TelemetryRecordType.nonFatalError,
        name: sanitizedError,
        timestamp: DateTime.now(),
        deliveredToFirebase: delivered,
        reason: sanitizedReason,
      ),
    );
  }

  void _appendRecord(TelemetryRecord record) {
    _records.insert(0, record);
    if (_records.length > maxLocalRecords) {
      _records.removeRange(maxLocalRecords, _records.length);
    }
  }
}

/// Implementasi in-memory deterministik untuk unit test & widget test.
class InMemoryMonitoringService extends MonitoringService {
  InMemoryMonitoringService({
    this.appVersion = '1.2.0+3',
    bool simulateFirebaseActive = false,
  }) : _isFirebaseActive = simulateFirebaseActive;

  @override
  final String appVersion;

  bool _isFirebaseActive;
  final List<TelemetryRecord> _records = [];

  @override
  bool get isFirebaseActive => _isFirebaseActive;

  @override
  List<TelemetryRecord> get records => List.unmodifiable(_records);

  @override
  Future<void> initialize() async {
    _isFirebaseActive = true;
  }

  @override
  Future<void> logEvent({
    required String name,
    Map<String, Object> parameters = const {},
  }) async {
    final sanitizedParams = LogSanitizer.sanitizeParameters(parameters);
    _records.insert(
      0,
      TelemetryRecord(
        type: TelemetryRecordType.analyticsEvent,
        name: name,
        timestamp: DateTime.now(),
        deliveredToFirebase: _isFirebaseActive,
        parameters: sanitizedParams,
      ),
    );
  }

  @override
  Future<void> recordNonFatalError(
    Object error,
    StackTrace stackTrace, {
    String? reason,
  }) async {
    _records.insert(
      0,
      TelemetryRecord(
        type: TelemetryRecordType.nonFatalError,
        name: LogSanitizer.sanitizeText(error.toString()),
        timestamp: DateTime.now(),
        deliveredToFirebase: _isFirebaseActive,
        reason: reason != null ? LogSanitizer.sanitizeText(reason) : null,
      ),
    );
  }
}

/// Riverpod provider global untuk [MonitoringService].
final monitoringServiceProvider = Provider<MonitoringService>(
  (ref) => FirebaseMonitoringService(),
);
