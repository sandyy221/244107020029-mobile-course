import 'package:flutter_test/flutter_test.dart';
import 'package:week5_offline_notes/data/repositories/note_repository.dart';

void main() {
  group('FakeNoteRepository - Unit Tests (Week 12)', () {
    late FakeNoteRepository repository;

    setUp(() {
      repository = FakeNoteRepository();
    });

    // Skenario 1: Kasus Sukses
    test('menambahkan dan mengambil catatan dengan urutan data yang benar (Arrange-Act-Assert)', () async {
      // Arrange
      expect(await repository.fetchNotes(), isEmpty);

      // Act
      final createdNote = await repository.addNote(
        title: 'Materi QA Week 12',
        body: 'Mempelajari Unit, Widget, dan Integration Test',
      );
      final notes = await repository.fetchNotes();

      // Assert
      expect(notes.length, 1);
      expect(notes.first.title, 'Materi QA Week 12');
      expect(
        notes.first.body,
        'Mempelajari Unit, Widget, dan Integration Test',
      );
      expect(notes.first.dirty, isTrue);
      expect(createdNote.id, isNotNull);
    });

    // Skenario 2: Kasus Tepi (Edge Cases)
    test('menolak penambahan catatan jika judul kosong atau hanya berisi whitespace', () async {
      // Arrange & Act & Assert
      expect(
        () => repository.addNote(title: ''),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => repository.addNote(title: '   '),
        throwsA(isA<ArgumentError>()),
      );
    });

    test(
      'menolak penambahan catatan jika judul melebihi batas 100 karakter',
      () async {
        // Arrange
        final longTitle = 'A' * 101;

        // Act & Assert
        expect(
          () => repository.addNote(title: longTitle),
          throwsA(isA<ArgumentError>()),
        );
      },
    );

    // Skenario 3: Kasus Kegagalan Terkendali (Simulated Exception)
    test('melemparkan exception ketika repository disimulasikan mengalami kegagalan database', () async {
      // Arrange: Fake dengan simulasi error database
      final errorRepo = FakeNoteRepository(
        error: Exception('Simulasi Database Disk Full / Read Error'),
      );

      // Act & Assert
      expect(
        () => errorRepo.fetchNotes(),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'pesan error',
            contains('Simulasi Database Disk Full'),
          ),
        ),
      );
      expect(
        () => errorRepo.addNote(title: 'Catatan Baru'),
        throwsA(isA<Exception>()),
      );
      expect(() => errorRepo.countDirty(), throwsA(isA<Exception>()));
    });

    // Skenario 4: State Sinkronisasi & Dirty Count
    test(
      'menghitung catatan dirty dan menandainya sebagai synced dengan benar',
      () async {
        // Arrange
        await repository.addNote(title: 'Catatan 1');
        await repository.addNote(title: 'Catatan 2');

        // Act & Assert
        expect(await repository.countDirty(), 2);

        final syncedCount = await repository.syncNotes();
        expect(syncedCount, 2);
        expect(await repository.countDirty(), 0);

        final notes = await repository.fetchNotes();
        expect(notes.every((n) => !n.dirty), isTrue);
      },
    );

    // Skenario 5: Penghapusan Catatan
    test(
      'menghapus catatan berdasarkan ID tanpa menghapus catatan lain',
      () async {
        // Arrange
        final note1 = await repository.addNote(title: 'Catatan Pertama');
        final note2 = await repository.addNote(title: 'Catatan Kedua');
        expect((await repository.fetchNotes()).length, 2);

        // Act
        await repository.deleteNote(note1.id!);
        final remaining = await repository.fetchNotes();

        // Assert
        expect(remaining.length, 1);
        expect(remaining.first.id, note2.id);
        expect(remaining.first.title, 'Catatan Kedua');
      },
    );
  });
}
