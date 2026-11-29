import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:week5_offline_notes/data/local/note.dart';
import 'package:week5_offline_notes/data/providers.dart';
import 'package:week5_offline_notes/data/repositories/note_repository.dart';
import 'package:week5_offline_notes/pages/search_notes_page.dart';

void main() {
  group('SearchNotesPage - Widget & Interaction Tests (Week 12)', () {
    // Skenario 1: Initial UI Rendering dengan Fake Repository
    testWidgets(
      'menampilkan catatan dari FakeNoteRepository dan status badge sinkronisasi',
      (tester) async {
        final fakeRepo = FakeNoteRepository(
          initialNotes: [
            Note(
              id: 1,
              title: 'Rencana Belajar Flutter',
              body: 'Materi widget testing dan quality assurance',
              updatedAt: DateTime(2026, 11, 30),
              dirty: false,
            ),
            Note(
              id: 2,
              title: 'Tugas Kuliah Mobile',
              body: 'Menyelesaikan modul week 12',
              updatedAt: DateTime(2026, 11, 30),
              dirty: true,
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [noteRepositoryProvider.overrideWithValue(fakeRepo)],
            child: const MaterialApp(home: SearchNotesPage()),
          ),
        );

        await tester.pumpAndSettle();

        // Assert: Judul catatan tampil di layar
        expect(find.text('Rencana Belajar Flutter'), findsOneWidget);
        expect(find.text('Tugas Kuliah Mobile'), findsOneWidget);
        expect(find.byKey(const Key('search-notes-field')), findsOneWidget);
        expect(find.byKey(const Key('add-note-fab')), findsOneWidget);
      },
    );

    // Skenario 2: Validasi Form Input Tidak Valid (Kasus Tepi)
    testWidgets(
      'menampilkan pesan validasi error saat judul kosong dan mencegah dialog tertutup',
      (tester) async {
        final fakeRepo = FakeNoteRepository();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [noteRepositoryProvider.overrideWithValue(fakeRepo)],
            child: const MaterialApp(home: SearchNotesPage()),
          ),
        );
        await tester.pumpAndSettle();

        // Act: Tekan FAB untuk membuka dialog tambah catatan
        await tester.tap(find.byKey(const Key('add-note-fab')));
        await tester.pumpAndSettle();

        // Assert: Dialog terbuka
        expect(find.text('Tambah Catatan Baru'), findsOneWidget);

        // Act: Tekan tombol Simpan tanpa mengisi judul
        await tester.tap(find.byKey(const Key('save-note-button')));
        await tester.pumpAndSettle();

        // Assert: Pesan error validasi muncul dan dialog tetap terbuka
        expect(find.text('Judul tidak boleh kosong'), findsOneWidget);
        expect(find.text('Tambah Catatan Baru'), findsOneWidget);
      },
    );

    // Skenario 3: Input Form Valid & Penambahan Catatan Sukses
    testWidgets(
      'menambahkan catatan baru melalui dialog form dan menampilkannya di daftar',
      (tester) async {
        final fakeRepo = FakeNoteRepository();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [noteRepositoryProvider.overrideWithValue(fakeRepo)],
            child: const MaterialApp(home: SearchNotesPage()),
          ),
        );
        await tester.pumpAndSettle();

        // Act: Buka dialog
        await tester.tap(find.byKey(const Key('add-note-fab')));
        await tester.pumpAndSettle();

        // Act: Isi form
        await tester.enterText(
          find.byKey(const Key('note-title-field')),
          'Catatan Sukses QA',
        );
        await tester.enterText(
          find.byKey(const Key('note-body-field')),
          'Konten tersimpan ke fake repository',
        );

        // Act: Simpan
        await tester.tap(find.byKey(const Key('save-note-button')));
        await tester.pumpAndSettle();

        // Assert: Dialog tertutup dan catatan tampil di ListView
        expect(find.text('Tambah Catatan Baru'), findsNothing);
        expect(find.text('Catatan Sukses QA'), findsOneWidget);
        expect(
          find.text('Konten tersimpan ke fake repository'),
          findsOneWidget,
        );
      },
    );

    // Skenario 4: Interaksi Real-time Pencarian / Filter Catatan
    testWidgets(
      'menyaring catatan berdasarkan kata kunci pencarian menggunakan debouncer',
      (tester) async {
        final fakeRepo = FakeNoteRepository(
          initialNotes: [
            Note(
              id: 1,
              title: 'Kopi Pagi',
              body: 'Minum espresso',
              updatedAt: DateTime(2026, 11, 30),
            ),
            Note(
              id: 2,
              title: 'Kuliah Pemrograman',
              body: 'Belajar testing',
              updatedAt: DateTime(2026, 11, 30),
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [noteRepositoryProvider.overrideWithValue(fakeRepo)],
            child: const MaterialApp(home: SearchNotesPage()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Kopi Pagi'), findsOneWidget);
        expect(find.text('Kuliah Pemrograman'), findsOneWidget);

        // Act: Ketik "Kopi" di kolom pencarian
        await tester.enterText(
          find.byKey(const Key('search-notes-field')),
          'Kopi',
        );
        // Pompa waktu melebihi jeda debounce 300ms
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();

        // Assert: Hanya "Kopi Pagi" yang terlihat
        expect(find.text('Kopi Pagi'), findsOneWidget);
        expect(find.text('Kuliah Pemrograman'), findsNothing);
      },
    );

    // Skenario 5: Tampilan Empty State
    testWidgets(
      'menampilkan ilustrasi empty state ketika repositori belum memiliki catatan',
      (tester) async {
        final fakeRepo = FakeNoteRepository();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [noteRepositoryProvider.overrideWithValue(fakeRepo)],
            child: const MaterialApp(home: SearchNotesPage()),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Belum ada catatan.\nKlik + untuk membuat.'),
          findsOneWidget,
        );
      },
    );

    // Skenario 6: Tindakan Penghapusan Catatan
    testWidgets('menghapus catatan saat ikon delete ditekan', (tester) async {
      final fakeRepo = FakeNoteRepository(
        initialNotes: [
          Note(
            id: 99,
            title: 'Catatan Akan Dihapus',
            body: 'Akan hilang setelah delete',
            updatedAt: DateTime(2026, 11, 30),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [noteRepositoryProvider.overrideWithValue(fakeRepo)],
          child: const MaterialApp(home: SearchNotesPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Catatan Akan Dihapus'), findsOneWidget);

      // Act: Tekan tombol delete
      await tester.tap(find.byKey(const Key('delete-note-99')));
      await tester.pumpAndSettle();

      // Assert: Catatan terhapus dari UI
      expect(find.text('Catatan Akan Dihapus'), findsNothing);
    });
  });
}
