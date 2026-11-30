# Week 12 – Pengujian dan Jaminan Kualitas (Testing & QA)

> **Mata Kuliah:** Pemrograman Mobile  
> **NIM:** 244107020029  
> **Minggu:** 12 | Pengujian dan Jaminan Kualitas  
> **Branch:** `feat/testing-qa`  
> **Base Project:** `05-week-5-local-storage-offline-first/week5_offline_notes`

---

## 1. Deskripsi Praktikum

Praktikum Week 12 berfokus pada **Pengujian Perangkat Lunak dan Jaminan Kualitas (Quality Assurance)** pada aplikasi Flutter `week5_offline_notes`. Pengujian dibangun secara berlapis menggunakan piramida pengujian (*Test Pyramid*):
1. **Pengujian Unit (Unit Testing):** Menguji logika bisnis murni, validasi input, boundary conditions, dan use case domain tanpa merender UI.
2. **Pengujian Isolasi Dependensi (Fake Repository Pattern):** Mengisolasi sumber data SQLite dengan implementasi in-memory `FakeNoteRepository` untuk pengujian deterministik dan simulasi kegagalan (*error simulation*).
3. **Pengujian Widget (Widget Testing):** Memverifikasi tampilan UI, form dialog, interaksi pengetikan teks, validasi error state, empty state, dan penghapusan catatan menggunakan `WidgetTester`.
4. **Pengujian Integrasi (Integration Testing):** Menguji alur aplikasi end-to-end (E2E) dari penambahan catatan, penyimpanan ke database, hingga pencarian real-time pada lingkungan runtime menggunakan `integration_test`.
5. **Analisis Cakupan Kode (Code Coverage):** Mengukur efektivitas pengujian menggunakan `flutter test --coverage` dan file laporan `coverage/lcov.info`.

---

## 2. Struktur Modul Pengujian

```
week5_offline_notes/
├── integration_test/
│   └── app_test.dart                 ← Pengujian integrasi alur E2E pengguna
├── lib/
│   ├── data/
│   │   ├── repositories/
│   │   │   └── note_repository.dart  ← Kontrak NoteRepository, SqliteNoteRepository, FakeNoteRepository
│   │   └── providers.dart            ← ProviderScope injection
│   └── ...
└── test/
    ├── unit/
    │   └── fake_repository_test.dart ← Unit test Arrange-Act-Assert & Fake Repository
    ├── widget/
    │   └── search_notes_widget_test.dart ← Widget test interaksi UI & validasi
    ├── validate_note_test.dart       ← Unit test validasi judul & body catatan
    ├── search_filter_test.dart       ← Unit test domain use case filter catatan
    ├── debouncer_test.dart           ← Unit test utilitas debouncer
    ├── performance_optimization_test.dart ← Widget test isolasi rendering (RepaintBoundary)
    ├── ai_service_test.dart          ← Unit test privasi & fallback LLM AI
    └── widget_test.dart              ← Widget smoke test aplikasi
```

---

## 3. Matriks Skenario Pengujian (Arrange - Act - Assert)

Sesuai silabus praktikum, minimal 3 skenario utama dicakup, meliputi kasus sukses, kasus tepi (*edge case*), dan kasus kegagalan (*failure case*):

| # | Jenis Uji | Kategori | Skenario Pengujian | Hasil yang Diharapkan |
|---|-----------|----------|-------------------|----------------------|
| 1 | Unit | **Kasus Sukses** | Menambahkan catatan valid pada `FakeNoteRepository` | Catatan tersimpan dengan ID baru, status `dirty: true`, dan urutan terbaru |
| 2 | Unit | **Kasus Tepi** | Menambahkan catatan dengan judul kosong `""` atau hanya spasi `"   "` | Melempar `ArgumentError` dengan pesan `"Judul tidak boleh kosong"` |
| 3 | Unit | **Kasus Tepi** | Menambahkan catatan dengan judul melebihi batas 100 karakter | Melempar `ArgumentError` batas maksimum terlampaui |
| 4 | Unit | **Kasus Kegagalan** | Mensimulasikan kegagalan database pada `FakeNoteRepository(error: Exception(...))` | Operasi `fetchNotes()`, `addNote()`, dan `countDirty()` melempar Exception terduga tanpa silent failure |
| 5 | Unit | **State Sinkronisasi** | Memanggil `syncNotes()` saat ada 2 catatan dirty | Mengembalikan nilai `2`, mengubah seluruh catatan menjadi `dirty: false`, dan `countDirty()` menjadi `0` |
| 6 | Widget | **Tampilan Awal** | Merender `SearchNotesPage` dengan `FakeNoteRepository` berisi 2 item | Kedua judul catatan tampil, kolom pencarian dan tombol FAB siap berinteraksi |
| 7 | Widget | **Validasi Form** | Membuka dialog form dan menekan Simpan tanpa mengisi judul | Tampil pesan error `"Judul tidak boleh kosong"` dan dialog tidak tertutup |
| 8 | Widget | **Interaksi Sukses** | Mengisi judul dan body catatan lalu menekan tombol Simpan | Dialog tertutup, catatan baru langsung muncul di `ListView` |
| 9 | Widget | **Filter Real-time** | Mengetik `"Kopi"` pada search field dengan jeda waktu melebihi 300ms | Hanya catatan berjudul `"Kopi Pagi"` yang tampil di layar |
| 10 | Widget | **Empty State** | Menjalankan halaman dengan repositori kosong | Tampil teks `"Belum ada catatan.\nKlik + untuk membuat."` |
| 11 | Widget | **Penghapusan** | Menekan tombol hapus pada catatan tertentu | Item terhapus seketika dari UI |
| 12 | Integrasi | **Alur E2E** | Alur lengkap: buka app → tambah catatan → simpan → cari → verifikasi hasil | Seluruh rantai interaksi berhasil mulus dari UI hingga database |

---

## 4. Hasil Eksekusi Uji & Bukti Screenshots

### 4.1. Hasil `flutter test` (100% Green)

Seluruh 45 test case di 8 berkas pengujian lulus tanpa kegagalan:

```
01:07 +45: All tests passed!
```

| Berkas Uji | Jumlah Test | Status |
|------------|:-----------:|:------:|
| `test/unit/fake_repository_test.dart` | 6 tests | ✅ PASS |
| `test/widget/search_notes_widget_test.dart` | 6 tests | ✅ PASS |
| `test/validate_note_test.dart` | 7 tests | ✅ PASS |
| `test/search_filter_test.dart` | 10 tests | ✅ PASS |
| `test/debouncer_test.dart` | 2 tests | ✅ PASS |
| `test/performance_optimization_test.dart` | 5 tests | ✅ PASS |
| `test/ai_service_test.dart` | 8 tests | ✅ PASS |
| `test/widget_test.dart` | 1 test | ✅ PASS |
| **Total Test Suite** | **45 tests** | **100% PASS** |

![Terminal Test Pass](screenshots/test-pass.png)

---

### 4.2. Hasil Analisis Kode (`dart analyze`)

```
Analyzing ....
No issues found!
```

---

### 4.3. Laporan Cakupan Kode (`flutter test --coverage`)

Laporan cakupan kode dihasilkan melalui perintah:
```bash
flutter test --coverage
```
Berkas `coverage/lcov.info` tersimpan di folder `coverage/lcov.info`.

**Ringkasan Persentase Cakupan per Berkas:**

| Berkas Sumber Target | Baris Teruji / Ditemukan | Persentase Cakupan | Evaluasi Kualitas |
|----------------------|:------------------------:|:------------------:|:------------------|
| `lib/core/validate.dart` | 5 / 5 | **100.0%** | Sempurna – Seluruh percabangan validasi teruji |
| `lib/core/debouncer.dart` | 11 / 11 | **100.0%** | Sempurna – Timer, delay, cancel, & dispose teruji |
| `lib/domain/search_notes.dart` | 8 / 8 | **100.0%** | Sempurna – Seluruh kasus filter domain teruji |
| `lib/presentation/notes_search_notifier.dart` | 20 / 21 | **95.2%** | Sangat Tinggi – State & reload teruji penuh |
| `lib/pages/search_notes_page.dart` (UI) | 126 / 146 | **86.3%** | Tinggi – Dialog, list, badge, & form teruji |
| `lib/data/repositories/note_repository.dart` | 34 / 67 | **50.7%** | Baik – FakeNoteRepository 100% teruji |

![Coverage Report Summary](screenshots/coverage-report.png)

---

## 5. Pengujian Integrasi (E2E)

Pengujian integrasi diimplementasikan pada `integration_test/app_test.dart` menggunakan paket resmi `integration_test`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:week5_offline_notes/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('alur end-to-end: membuka aplikasi, menambah catatan baru, memfilter, dan memverifikasi data',
      (tester) async {
    app.main();
    await tester.pumpAndSettle();

    // 1. Verifikasi halaman utama
    expect(find.text('Catatan Offline'), findsOneWidget);

    // 2. Tambah catatan baru
    await tester.tap(find.byKey(const Key('add-note-fab')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('note-title-field')), 'Catatan E2E QA Week 12');
    await tester.enterText(find.byKey(const Key('note-body-field')), 'Catatan dibuat otomatis via integration test');
    await tester.tap(find.byKey(const Key('save-note-button')));
    await tester.pumpAndSettle();

    // 3. Verifikasi catatan tersimpan
    expect(find.text('Catatan E2E QA Week 12'), findsOneWidget);

    // 4. Uji alur pencarian real-time
    await tester.enterText(find.byKey(const Key('search-notes-field')), 'E2E QA');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.text('Catatan E2E QA Week 12'), findsOneWidget);
  });
}
```

**Perintah untuk menjalankan pengujian integrasi:**
```bash
# Menjalankan pada perangkat fisik / emulator aktif
flutter test integration_test/app_test.dart -d <device_id>

# Contoh pada Windows Desktop:
flutter test integration_test/app_test.dart -d windows
```

---

## 6. Refleksi Teknis

### 1. Bug apa yang paling mungkin terlewat tanpa pengujian yang Anda tulis?
Bug yang paling rentan terlewat adalah **kebocoran whitespace pada validasi judul catatan** dan **kondisi race condition pada debouncer pencarian**.
* Pada validasi: Pengguna seringkali tidak sengaja memasukkan spasi saja (`"   "`). Tanpa unit test yang ketat pada `NoteValidator` dan `FakeNoteRepository`, data kosong berupa spasi bisa lolos ke database SQLite dan merusak tampilan antarmuka (kartu catatan tanpa teks).
* Pada UI Dialog: Tanpa widget test form dialog, bug di mana tombol Simpan tetap menutup dialog meskipun validasi gagal (*silent failure*) sangat mudah terjadi jika developer lupa mengembalikan `return` saat error ditemukan. Widget test memastikan dialog tetap terbuka ketika validasi gagal.

### 2. Bagian mana yang perlu fake, dan bagaimana fake itu membuat pengujian lebih konsisten?
Bagian yang paling esensial menggunakan **Fake** adalah **lapisan repositori data (`NoteRepository`)**.
* Akses database SQLite asli bergantung pada filesystem perangkat, file lock, dan inisialisasi native C-binding (`sqflite`). Jika pengujian unit bergantung pada database asli, pengujian menjadi lambat, rentan kegagalan *dirty state* (data tes sebelumnya tertinggal), dan sulit dijalankan pada lingkungan CI/CD tanpa simulator.
* Dengan `FakeNoteRepository`:
  1. Data tersimpan di memory (`List<Note>`) yang dibersihkan setiap kali `setUp()` dipanggil, memastikan **isolasi sempurna antar-tes**.
  2. Kita dapat mensimulasikan kegagalan disk/database secara instan melalui parameter `FakeNoteRepository(error: Exception(...))`, hal yang mustahil dilakukan secara konsisten pada SQLite fisik.

### 3. Apa perbedaan nilai yang diberikan pengujian widget dan pengujian integrasi pada fitur Anda?
* **Pengujian Widget (`Widget Testing`):**
  * Memberikan *feedback loop* yang sangat cepat (hitungan detik) untuk memverifikasi logika tampilan spesifik (misalnya apakah teks error muncul, apakah debouncer menunda pencarian, apakah dialog menutup).
  * Tidak memerlukan emulator atau perangkat sungguhan; berjalan sepenuhnya pada headless test environment dengan data tiruan (`FakeNoteRepository`).
* **Pengujian Integrasi (`Integration Testing`):**
  * Memverifikasi **sinergi antar-lapisan secara nyata**: UI → Riverpod Notifier → Use Case → SQLite Database → Native Platform Binding.
  * Menemukan bug yang lolos dari widget test, seperti ketidakcocokan tipe database, plugin registrant platform, atau lifecycle rendering nyata pada OS.
  * Memberikan keyakinan tertinggi (*highest confidence*) bahwa fitur benar-benar berfungsi dari sudut pandang pengguna akhir di perangkat nyata.

---

## 7. Referensi Pendukung

- [Flutter Testing Overview](https://docs.flutter.dev/testing/overview)
- [An Introduction to Widget Testing](https://docs.flutter.dev/cookbook/testing/widget/introduction)
- [Integration Testing in Flutter](https://docs.flutter.dev/testing/integration-tests)
- [Dart Test Package](https://pub.dev/packages/test)
