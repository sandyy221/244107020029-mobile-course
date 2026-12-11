import 'dart:developer' as developer;
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_config.dart';
import '../core/log_sanitizer.dart';

/// Membangun instance [Dio] standar dengan hardening keamanan (Week 15):
/// 1. Memastikan `baseUrl` hanya menggunakan HTTPS.
/// 2. Menonaktifkan verbose `LogInterceptor` pada build release agar header,
///    token, atau payload tidak bocor ke logcat sistem.
/// 3. Menyamarkan seluruh log jaringan pada mode debug menggunakan [LogSanitizer].
Dio buildSecureDio({String? baseUrl}) {
  final resolvedUrl = baseUrl ?? AppConfig.apiBaseUrl;
  if (!AppConfig.isSecureHttpsUrl(resolvedUrl)) {
    throw ArgumentError.value(
      resolvedUrl,
      'baseUrl',
      'Endpoint API wajib menggunakan skema HTTPS (OWASP M5).',
    );
  }

  final dio = Dio(
    BaseOptions(
      baseUrl: resolvedUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      sendTimeout: const Duration(seconds: 10),
    ),
  );

  if (kDebugMode) {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          developer.log(
            'HTTP ${options.method} ${LogSanitizer.sanitizeText(options.uri.toString())}',
            name: 'network.debug',
          );
          handler.next(options);
        },
        onResponse: (response, handler) {
          developer.log(
            'HTTP ${response.statusCode} ${LogSanitizer.sanitizeText(response.requestOptions.path)}',
            name: 'network.debug',
          );
          handler.next(response);
        },
        onError: (error, handler) {
          developer.log(
            'HTTP ERROR ${error.response?.statusCode ?? '-'} '
            '${LogSanitizer.sanitizeText(error.message ?? 'unknown')}',
            name: 'network.debug',
          );
          handler.next(error);
        },
      ),
    );
  }

  return dio;
}

/// Membangun instance [Dio] dengan certificate pinning ketat untuk backend
/// yang dikendalikan sendiri (OWASP M5 — pertahanan berlapis di atas TLS).
///
/// - Menggunakan `SecurityContext(withTrustedRoots: false)` sehingga hanya CA
///   yang dipin secara eksplisit pada [pinnedCaBytes] yang diterima.
/// - `badCertificateCallback` selalu mengembalikan `false` agar sertifikat
///   tidak dikenal atau palsu ditolak, bukan dilewatkan.
Dio buildPinnedDio(List<int> pinnedCaBytes, {String? baseUrl}) {
  if (pinnedCaBytes.isEmpty) {
    throw ArgumentError.value(
      pinnedCaBytes,
      'pinnedCaBytes',
      'Bytes sertifikat CA untuk certificate pinning tidak boleh kosong.',
    );
  }

  final context = SecurityContext(withTrustedRoots: false)
    ..setTrustedCertificatesBytes(pinnedCaBytes);

  final dio = buildSecureDio(baseUrl: baseUrl);
  dio.httpClientAdapter = IOHttpClientAdapter(
    createHttpClient: () {
      final client = HttpClient(context: context);
      client.badCertificateCallback = (_, _, _) => false;
      return client;
    },
  );
  return dio;
}

final dioProvider = Provider<Dio>((ref) => buildSecureDio());
