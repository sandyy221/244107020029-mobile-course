import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:week5_offline_notes/ai/ai_service.dart';
import 'package:week5_offline_notes/core/app_config.dart';
import 'package:week5_offline_notes/core/token_store.dart';
import 'package:week5_offline_notes/data/api_client.dart';

void main() {
  group('TokenStore - Unit & Negative Tests Siklus Hidup Token (Week 15)', () {
    test('save menyimpan access dan refresh token, lalu clear menghapus keduanya saat logout', () async {
      final store = FakeTokenStore();
      expect(await store.hasValidSession(), isFalse);

      await store.save('access_dummy_token', 'refresh_dummy_token');
      expect(await store.hasValidSession(), isTrue);
      expect(await store.readAccess(), equals('access_dummy_token'));
      expect(await store.readRefresh(), equals('refresh_dummy_token'));

      await store.clear();
      expect(await store.readAccess(), isNull);
      expect(await store.readRefresh(), isNull);
      expect(await store.hasValidSession(), isFalse);
    });

    test(
      'uji negatif: menolak penyimpanan access token atau refresh token kosong',
      () async {
        final store = FakeTokenStore();

        await expectLater(
          () => store.save('   ', 'refresh_valid'),
          throwsArgumentError,
        );
        await expectLater(
          () => store.save('access_valid', ''),
          throwsArgumentError,
        );
        expect(await store.hasValidSession(), isFalse);
      },
    );

    test('SecureTokenStore menyimpan dan menghapus kredensial lewat FlutterSecureStorage', () async {
      FlutterSecureStorage.setMockInitialValues({});
      final store = SecureTokenStore();

      await store.save('acc_sec_123', 'ref_sec_456');
      expect(await store.readAccess(), equals('acc_sec_123'));
      expect(await store.readRefresh(), equals('ref_sec_456'));
      expect(await store.hasValidSession(), isTrue);

      await store.clear();
      expect(await store.readAccess(), isNull);
      expect(await store.readRefresh(), isNull);
      expect(await store.hasValidSession(), isFalse);
    });
  });

  group('AiService - Negative Security Tests & Redaksi Error (Week 15)', () {
    test(
      'uji negatif: respons HTTP 401 ditangani aman tanpa membocorkan API key',
      () async {
        const fakeApiKey = 'AIzaSyDummySecretKeyForTest1234567890';
        FlutterSecureStorage.setMockInitialValues({'ai_api_key': fakeApiKey});

        final mockClient = MockClient((request) async {
          expect(request.url.queryParameters.containsKey('key'), isFalse);
          expect(request.headers['x-goog-api-key'], equals(fakeApiKey));
          return http.Response('{"error":"unauthorized"}', 401);
        });

        final service = AiService(client: mockClient);
        final msg = await service.askWithFallback('Tips belajar mobile');

        expect(msg.isOfflineFallback, isTrue);
        expect(msg.text, contains('HTTP 401'));
        expect(msg.text, isNot(contains(fakeApiKey)));
      },
    );

    test(
      'uji negatif: respons HTTP 403 ditangani aman tanpa membocorkan API key',
      () async {
        const fakeApiKey = 'AIzaSyDummyForbiddenKeyTest1234567890';
        FlutterSecureStorage.setMockInitialValues({'ai_api_key': fakeApiKey});

        final mockClient = MockClient((request) async {
          return http.Response('{"error":"forbidden"}', 403);
        });

        final service = AiService(client: mockClient);
        final msg = await service.askWithFallback('Beri ide judul');

        expect(msg.isOfflineFallback, isTrue);
        expect(msg.text, contains('HTTP 403'));
        expect(msg.text, isNot(contains(fakeApiKey)));
      },
    );

    test('uji negatif: exception jaringan dengan API key dan URL privat disamarkan di fallback', () async {
      const fakeApiKey = 'AIzaSyLeakedInExceptionTest1234567890';
      FlutterSecureStorage.setMockInitialValues({'ai_api_key': fakeApiKey});

      final mockClient = MockClient((request) async {
        throw Exception(
          'Koneksi gagal ke http://192.168.1.99:8080/proxy?key=$fakeApiKey',
        );
      });

      final service = AiService(client: mockClient);
      final msg = await service.askWithFallback('Ringkas catatan');

      expect(msg.isOfflineFallback, isTrue);
      expect(msg.text, isNot(contains(fakeApiKey)));
      expect(msg.text, isNot(contains('192.168.1.99')));
      expect(msg.text, contains('[REDACTED_PRIVATE_URL]'));
    });

    test('sanitizePrompt menyamarkan telepon, email, JWT, Bearer token, dan URL privat', () {
      final service = AiService();
      const raw =
          'Hubungi 081234567890 atau mhs@polinema.ac.id dengan '
          'Bearer secret_bearer_999 dan http://localhost:3000/internal';

      final cleaned = service.sanitizePrompt(raw);

      expect(cleaned, contains('[NOMOR_DISAMARKAN]'));
      expect(cleaned, contains('[REDACTED_EMAIL]'));
      expect(cleaned, contains('Bearer [REDACTED_TOKEN]'));
      expect(cleaned, contains('[REDACTED_PRIVATE_URL]'));
      expect(cleaned, isNot(contains('081234567890')));
      expect(cleaned, isNot(contains('mhs@polinema.ac.id')));
      expect(cleaned, isNot(contains('secret_bearer_999')));
      expect(cleaned, isNot(contains('localhost:3000')));
    });
  });

  group('Network & Config Hardening Tests (Week 15 - OWASP M5 & M6)', () {
    test('AppConfig.isSecureHttpsUrl hanya mengizinkan HTTPS valid', () {
      expect(AppConfig.isSecureHttpsUrl('https://api.example.ac.id'), isTrue);
      expect(AppConfig.isSecureHttpsUrl(AppConfig.apiBaseUrl), isTrue);

      expect(AppConfig.isSecureHttpsUrl('http://api.example.ac.id'), isFalse);
      expect(AppConfig.isSecureHttpsUrl('http://192.168.1.10/api'), isFalse);
      expect(AppConfig.isSecureHttpsUrl(''), isFalse);
      expect(AppConfig.isSecureHttpsUrl('https://'), isFalse);
    });

    test('uji negatif: buildSecureDio menolak URL HTTP cleartext dan tidak memakai raw LogInterceptor', () {
      expect(
        () => buildSecureDio(baseUrl: 'http://insecure.example.com'),
        throwsArgumentError,
      );

      final dio = buildSecureDio(baseUrl: 'https://api.example.ac.id');
      expect(dio.options.baseUrl, equals('https://api.example.ac.id'));
      expect(dio.interceptors.whereType<LogInterceptor>(), isEmpty);
    });

    test('uji negatif: buildPinnedDio menolak bytes sertifikat kosong atau tidak valid', () {
      expect(() => buildPinnedDio(const []), throwsArgumentError);

      final invalidPemBytes = 'BUKAN_SERTIFIKAT_PEM_VALID'.codeUnits;
      expect(
        () => buildPinnedDio(
          invalidPemBytes,
          baseUrl: 'https://api.example.ac.id',
        ),
        throwsA(isA<TlsException>()),
      );
    });
  });
}
