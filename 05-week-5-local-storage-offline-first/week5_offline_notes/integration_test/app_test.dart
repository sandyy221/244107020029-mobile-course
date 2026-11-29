import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:week5_offline_notes/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Aplikasi Catatan Offline - Integration Tests (Week 12 E2E Flow)', () {
    testWidgets(
      'alur end-to-end: membuka aplikasi, menambah catatan baru, memfilter, dan memverifikasi data',
      (tester) async {
        // 1. Jalankan aplikasi utama
        app.main();
        await tester.pumpAndSettle();

        // Verifikasi aplikasi terbuka dan berada di halaman utama
        expect(find.text('Catatan Offline'), findsOneWidget);
        expect(find.byKey(const Key('search-notes-field')), findsOneWidget);
        expect(find.byKey(const Key('add-note-fab')), findsOneWidget);

        // 2. Tambahkan catatan baru melalui interaksi pengguna nyata
        await tester.tap(find.byKey(const Key('add-note-fab')));
        await tester.pumpAndSettle();

        // Verifikasi dialog input tampil
        expect(find.text('Tambah Catatan Baru'), findsOneWidget);

        // Isi judul dan body catatan
        await tester.enterText(
          find.byKey(const Key('note-title-field')),
          'Catatan E2E QA Week 12',
        );
        await tester.enterText(
          find.byKey(const Key('note-body-field')),
          'Catatan dibuat otomatis via integration test',
        );
        await tester.pumpAndSettle();

        // Tekan tombol simpan
        await tester.tap(find.byKey(const Key('save-note-button')));
        await tester.pumpAndSettle();

        // 3. Verifikasi catatan berhasil disimpan dan tampil di list
        expect(find.text('Catatan E2E QA Week 12'), findsOneWidget);
        expect(
          find.text('Catatan dibuat otomatis via integration test'),
          findsOneWidget,
        );

        // 4. Uji alur pencarian real-time pada catatan yang baru dibuat
        await tester.enterText(
          find.byKey(const Key('search-notes-field')),
          'E2E QA',
        );
        // Tunggu debounce delay
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();

        // Verifikasi hasil filter
        expect(find.text('Catatan E2E QA Week 12'), findsOneWidget);

        // Bersihkan pencarian
        await tester.enterText(find.byKey(const Key('search-notes-field')), '');
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();
      },
    );
  });
}
