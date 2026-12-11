import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:week5_offline_notes/core/log_sanitizer.dart';
import 'package:week5_offline_notes/core/monitoring_service.dart';
import 'package:week5_offline_notes/pages/beta_telemetry_page.dart';

void main() {
  group('LogSanitizer - Unit Test Privasi Log & AI (Week 14)', () {
    test('menyamarkan email, telepon, JWT, Bearer token, API key, dan URL privat', () {
      const rawLog =
          'User tester@polinema.ac.id (+6281234567890) gagal akses '
          'http://192.168.1.20:8080/internal dengan '
          'Authorization: Bearer abcDEF12345_token dan '
          'key AIzaSyDummyKeyExample1234567890 serta '
          'jwt eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0NTY3OCJ9.signaturePart123 '
          'dan password=rahasia_super';

      final sanitized = LogSanitizer.sanitizeText(rawLog);

      expect(sanitized, isNot(contains('tester@polinema.ac.id')));
      expect(sanitized, isNot(contains('81234567890')));
      expect(sanitized, isNot(contains('192.168.1.20')));
      expect(sanitized, isNot(contains('abcDEF12345_token')));
      expect(sanitized, isNot(contains('AIzaSyDummyKeyExample1234567890')));
      expect(sanitized, isNot(contains('eyJhbGciOiJIUzI1NiJ9')));
      expect(sanitized, isNot(contains('rahasia_super')));

      expect(sanitized, contains('[REDACTED_EMAIL]'));
      expect(sanitized, contains('[REDACTED_PHONE]'));
      expect(sanitized, contains('[REDACTED_PRIVATE_URL]'));
      expect(sanitized, contains('[REDACTED_TOKEN]'));
      expect(sanitized, contains('[REDACTED_API_KEY]'));
      expect(sanitized, contains('[REDACTED_JWT]'));
      expect(sanitized, contains('password=[REDACTED_SECRET]'));
    });

    test(
      'membuang parameter terlarang dan mempertahankan metadata non-sensitif',
      () {
        final sanitized = LogSanitizer.sanitizeParameters({
          'screen_name': 'home',
          'synced_count': 4,
          'has_body': true,
          'email': 'mahasiswa@example.com',
          'token': 'secret_token_xyz',
          'note_body': 'Isi catatan rahasia pengguna',
          'user_id': 'usr_9981',
          'context_info': 'Error dari http://localhost:3000/api',
        });

        expect(sanitized['screen_name'], equals('home'));
        expect(sanitized['synced_count'], equals(4));
        expect(sanitized['has_body'], equals('true'));
        expect(
          sanitized['context_info'],
          equals('Error dari [REDACTED_PRIVATE_URL]'),
        );

        expect(sanitized.containsKey('email'), isFalse);
        expect(sanitized.containsKey('token'), isFalse);
        expect(sanitized.containsKey('note_body'), isFalse);
        expect(sanitized.containsKey('user_id'), isFalse);
      },
    );

    test('memotong nilai string parameter yang melebihi 100 karakter', () {
      final longValue = 'a' * 150;
      final sanitized = LogSanitizer.sanitizeParameters({'label': longValue});

      expect((sanitized['label'] as String).length, equals(100));
    });
  });

  group('MonitoringService - Unit Test Telemetry (Week 14)', () {
    test(
      'logBetaFeedbackSent mencatat event beta_feedback_sent non-sensitif',
      () async {
        final service = InMemoryMonitoringService(
          appVersion: '1.2.0+3',
          simulateFirebaseActive: true,
        );

        await service.logBetaFeedbackSent(
          screenName: 'home',
          category: 'performance',
        );

        expect(service.records, hasLength(1));
        final record = service.records.first;
        expect(record.type, equals(TelemetryRecordType.analyticsEvent));
        expect(record.name, equals('beta_feedback_sent'));
        expect(record.deliveredToFirebase, isTrue);
        expect(record.parameters['screen_name'], equals('home'));
        expect(record.parameters['feedback_category'], equals('performance'));
        expect(record.parameters['app_version'], equals('1.2.0+3'));
      },
    );

    test(
      'recordNonFatalError menyamarkan kredensial sebelum dicatat',
      () async {
        final service = InMemoryMonitoringService();

        await service.recordNonFatalError(
          Exception('Gagal login untuk user@domain.com dengan token=abc12345'),
          StackTrace.current,
          reason: 'Endpoint http://10.0.2.2:8000/auth gagal',
        );

        expect(service.records, hasLength(1));
        final record = service.records.first;
        expect(record.type, equals(TelemetryRecordType.nonFatalError));
        expect(record.name, isNot(contains('user@domain.com')));
        expect(record.name, isNot(contains('abc12345')));
        expect(record.name, contains('[REDACTED_EMAIL]'));
        expect(record.reason, contains('[REDACTED_PRIVATE_URL]'));
      },
    );
  });

  group('BetaTelemetryPage - Widget Test Uji Telemetry (Week 14)', () {
    testWidgets(
      'menampilkan versi kandidat rilis serta mencatat event beta_feedback_sent dan non-fatal error',
      (tester) async {
        final fakeMonitoring = InMemoryMonitoringService(appVersion: '1.2.0+3');

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              monitoringServiceProvider.overrideWithValue(fakeMonitoring),
            ],
            child: const MaterialApp(home: BetaTelemetryPage()),
          ),
        );

        expect(find.text('Versi Build: 1.2.0+3'), findsOneWidget);

        // 1. Pilih kategori Performa & kirim event Analytics beta_feedback_sent
        await tester.tap(find.text('Performa'));
        await tester.pumpAndSettle();

        final feedbackBtn = find.byKey(const Key('send-beta-feedback-btn'));
        await tester.ensureVisible(feedbackBtn);
        await tester.tap(feedbackBtn);
        await tester.pumpAndSettle();

        expect(fakeMonitoring.records, hasLength(1));
        expect(fakeMonitoring.records.first.name, equals('beta_feedback_sent'));
        expect(
          fakeMonitoring.records.first.parameters['feedback_category'],
          equals('performance'),
        );

        // 2. Scroll ke tombol non-fatal error uji Crashlytics & kirim
        final nonFatalBtn = find.byKey(const Key('send-non-fatal-error-btn'));
        await tester.scrollUntilVisible(
          nonFatalBtn,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(nonFatalBtn);
        await tester.pumpAndSettle();

        expect(fakeMonitoring.records, hasLength(2));
        expect(
          fakeMonitoring.records.first.type,
          equals(TelemetryRecordType.nonFatalError),
        );

        // 3. Scroll ke riwayat telemetry untuk memastikan event & error tampil di UI
        await tester.scrollUntilVisible(
          find.text('beta_feedback_sent'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('beta_feedback_sent'), findsOneWidget);
        expect(
          find.textContaining('Simulasi non-fatal error uji beta Week 14'),
          findsOneWidget,
        );
      },
    );
  });
}
