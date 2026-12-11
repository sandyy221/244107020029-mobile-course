import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'core/monitoring_service.dart';
import 'pages/search_notes_page.dart';
import 'pages/settings_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inisialisasi sqflite factory berdasarkan platform:
  // 1. Web: sqflite_common_ffi_web (sqlite3.wasm)
  // 2. Desktop (Windows/Linux/macOS): sqflite_common_ffi
  // 3. Mobile (Android/iOS): sqflite native
  if (kIsWeb) {
    databaseFactory = databaseFactoryFfiWebNoWebWorker;
  } else if (defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux ||
      defaultTargetPlatform == TargetPlatform.macOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  // Inisialisasi Firebase Crashlytics & Analytics (Week 14) dengan graceful fallback.
  final monitoringService = FirebaseMonitoringService();
  await monitoringService.initialize();

  runApp(
    // Wajib ada ProviderScope agar Riverpod bisa berjalan
    ProviderScope(
      overrides: [
        monitoringServiceProvider.overrideWithValue(monitoringService),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Membaca status dark mode (AsyncValue)
    final darkModeAsync = ref.watch(darkModeProvider);

    return darkModeAsync.when(
      data: (isDark) => MaterialApp(
        title: 'Offline Notes',
        debugShowCheckedModeBanner: false,
        themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
        theme: ThemeData.light(useMaterial3: true),
        darkTheme: ThemeData.dark(useMaterial3: true),
        home: const SearchNotesPage(),
      ),
      loading: () => const MaterialApp(
        home: Scaffold(body: Center(child: CircularProgressIndicator())),
      ),
      error: (_, _) => MaterialApp(
        theme: ThemeData.light(useMaterial3: true),
        home: const SearchNotesPage(),
      ),
    );
  }
}
