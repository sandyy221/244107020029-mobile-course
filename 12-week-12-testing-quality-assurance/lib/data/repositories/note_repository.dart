import 'package:sqflite/sqflite.dart';

import '../../core/validate.dart';
import '../local/db.dart';
import '../local/note.dart';

/// Kontrak abstraksi repositori catatan untuk memudahkan pengujian (Week 12).
abstract interface class NoteRepository {
  factory NoteRepository({Future<Database> Function()? openDb}) =
      SqliteNoteRepository;

  Future<List<Note>> fetchNotes();
  Future<Note> addNote({required String title, String body = ''});
  Future<void> deleteNote(int id);
  Future<int> countDirty();
  Future<void> markAllSynced();
  Future<int> syncNotes();
}

/// Implementasi SQLite sungguhan untuk production.
class SqliteNoteRepository implements NoteRepository {
  SqliteNoteRepository({Future<Database> Function()? openDb})
    : _openDb = openDb ?? openNotesDb;

  final Future<Database> Function() _openDb;

  @override
  Future<List<Note>> fetchNotes() async {
    final db = await _openDb();
    final rows = await db.query('notes', orderBy: 'updated_at DESC');
    return rows.map(Note.fromMap).toList();
  }

  @override
  Future<Note> addNote({required String title, String body = ''}) async {
    final titleError = NoteValidator.validateTitle(title);
    if (titleError != null) {
      throw ArgumentError(titleError);
    }

    final db = await _openDb();
    final note = Note(
      title: title.trim(),
      body: body.trim(),
      updatedAt: DateTime.now(),
      dirty: true,
    );
    final id = await db.insert('notes', note.toMap());
    return Note(
      id: id,
      title: note.title,
      body: note.body,
      updatedAt: note.updatedAt,
      dirty: true,
    );
  }

  @override
  Future<void> deleteNote(int id) async {
    final db = await _openDb();
    await db.delete('notes', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<int> countDirty() async {
    final db = await _openDb();
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM notes WHERE dirty = 1',
    );
    return ((rows.first['c'] as num?)?.toInt() ?? 0);
  }

  @override
  Future<void> markAllSynced() async {
    final db = await _openDb();
    await db.update('notes', {'dirty': 0}, where: 'dirty = 1');
  }

  @override
  Future<int> syncNotes() async {
    final dirtyCount = await countDirty();
    if (dirtyCount == 0) return 0;

    await Future.delayed(const Duration(seconds: 1));
    await markAllSynced();

    return dirtyCount;
  }
}

/// Fake Repository untuk pengujian unit dan widget (Week 12).
/// Mengisolasi akses SQLite sehingga pengujian berjalan cepat, independen,
/// dan dapat menguji kasus sukses maupun simulasi kegagalan (error).
class FakeNoteRepository implements NoteRepository {
  FakeNoteRepository({List<Note>? initialNotes, this.error})
    : _notes = initialNotes != null ? List<Note>.of(initialNotes) : [];

  final List<Note> _notes;
  final Exception? error;

  @override
  Future<List<Note>> fetchNotes() async {
    if (error != null) throw error!;
    return List.unmodifiable(_notes);
  }

  @override
  Future<Note> addNote({required String title, String body = ''}) async {
    if (error != null) throw error!;
    final titleError = NoteValidator.validateTitle(title);
    if (titleError != null) {
      throw ArgumentError(titleError);
    }

    final note = Note(
      id: _notes.length + 1,
      title: title.trim(),
      body: body.trim(),
      updatedAt: DateTime.now(),
      dirty: true,
    );
    _notes.insert(0, note);
    return note;
  }

  @override
  Future<void> deleteNote(int id) async {
    if (error != null) throw error!;
    _notes.removeWhere((n) => n.id == id);
  }

  @override
  Future<int> countDirty() async {
    if (error != null) throw error!;
    return _notes.where((n) => n.dirty).length;
  }

  @override
  Future<void> markAllSynced() async {
    if (error != null) throw error!;
    for (int i = 0; i < _notes.length; i++) {
      _notes[i] = Note(
        id: _notes[i].id,
        title: _notes[i].title,
        body: _notes[i].body,
        updatedAt: _notes[i].updatedAt,
        dirty: false,
      );
    }
  }

  @override
  Future<int> syncNotes() async {
    if (error != null) throw error!;
    final dirtyCount = await countDirty();
    if (dirtyCount == 0) return 0;
    await markAllSynced();
    return dirtyCount;
  }
}
