# Week 14 – Deployment dan Monitoring

> **Mata Kuliah:** Pemrograman Mobile  
> **NIM:** 244107020029  
> **Minggu:** 14 | Deployment dan Monitoring  
> **Branch:** `feat/deployment-monitoring`  
> **Base Project:** `05-week-5-local-storage-offline-first/week5_offline_notes`  
> **Kandidat Rilis:** `v1.2.0+3`  
> **Release Report Lengkap:** [docs/release-report.md](docs/release-report.md)

---

## 1. Deskripsi Praktikum

Praktikum Week 14 melanjutkan pipeline CI/CD dari Week 13 ke tahap **penyiapan kandidat rilis beta, distribusi terbatas, serta pemantauan crash dan perilaku penggunaan (telemetry)** secara aman dan bertanggung jawab. Fokus utama meliputi:
1. Menyiapkan kandidat rilis terukur (`versionName: 1.2.0`, `versionCode: 3`) beserta konfigurasi signing Gradle yang aman dari kebocoran secret dan artefak **Android App Bundle (AAB)**.
2. Mengintegrasikan **Firebase Crashlytics** dan **Firebase Analytics** melalui abstraksi `MonitoringService` dengan *graceful fallback* dan perlindungan privasi **`LogSanitizer`**.
3. Menyediakan halaman **Diagnostik & Beta Telemetry** (`BetaTelemetryPage`) beserta 6 unit & widget test baru untuk memverifikasi event non-sensitif dan laporan *non-fatal error*.
4. Mendokumentasikan laporan rilis berbasis bukti pada [docs/release-report.md](docs/release-report.md), termasuk keterbatasan layanan eksternal secara jujur dan praktik analisis log berbantuan AI yang aman.

---

## 2. Arsitektur Rilis & Monitoring

```text
Commit Terverifikasi (51/51 tests, 0 lint infos)
          │
          ▼
  Versi 1.2.0+3 (pubspec.yaml) & Release Signing (key.properties / fallback dev)
          │
          ▼
  flutter build appbundle --release ──▶ app-release.aab (privat, tidak di-commit)
          │
          ▼
  Distribusi Terbatas (Play Console Internal Testing / Firebase App Distribution / CI Artifact Privat)
          │
          ▼
  Aplikasi Berjalan (main.dart ──▶ MonitoringService.initialize())
          ├── FlutterError.onError ──▶ FirebaseCrashlytics.recordFlutterFatalError
          ├── PlatformDispatcher.onError ──▶ FirebaseCrashlytics.recordError(fatal: true)
          ├── LogSanitizer ──▶ Redaksi PII, token, API key, URL privat & blokir key terlarang
          └── Event Non-Sensitif (beta_feedback_sent, note_created, notes_synced) ──▶ FirebaseAnalytics
```

---

## 3. Ringkasan Implementasi Teknis

### 3.1. Kandidat Rilis & Keamanan Signing
- **`pubspec.yaml`**: Versi dinaikkan dari `1.1.0+2` menjadi `1.2.0+3`.
- **`android/app/build.gradle.kts`**: Memuat `android/key.properties` bila tersedia untuk `signingConfigs.release`, dengan fallback ke `debug` untuk lingkungan dev/PR agar keystore tidak pernah dimasukkan ke Git.
- **`android/key.properties.example`**: Template konfigurasi signing tanpa nilai rahasia.
- **`.gitignore`**: Memblokir `/android/key.properties`, `*.jks`, `*.keystore`, dan `*.p12`.
- **`android/gradle.properties`**: Menambahkan `kotlin.incremental=false` dan `-Xmx2G -XX:MaxMetaspaceSize=512m` + `org.gradle.workers.max=2` untuk mengatasi kendala Kotlin incremental cache lintas drive Windows dan JVM OOM saat R8 minification.

### 3.2. Firebase Crashlytics, Analytics & LogSanitizer
- **`lib/core/log_sanitizer.dart`**:
  - `sanitizeText(String)`: menyamarkan email, nomor telepon, JWT, Bearer token, API key (`AIza...`, `sk-...`), pasangan `password/secret/token=...`, serta URL privat (`localhost`, `127.0.0.1`, `10.x.x.x`, `192.168.x.x`).
  - `sanitizeParameters(Map<String, Object>)`: membuang key sensitif (`email`, `password`, `token`, `note_body`, `user_id`, dll.) dan membatasi panjang string maksimal 100 karakter.
- **`lib/core/monitoring_service.dart`**:
  - `FirebaseMonitoringService`: memanggil `Firebase.initializeApp()`, memasang `FlutterError.onError` dan `PlatformDispatcher.instance.onError` saat aktif, serta memiliki *graceful fallback* ke mode diagnostik lokal jika konfigurasi Firebase belum tersedia pada perangkat/desktop/test.
  - `InMemoryMonitoringService`: implementasi deterministik untuk pengujian otomatis.
- **`lib/pages/beta_telemetry_page.dart`**:
  - Menampilkan versi kandidat `1.2.0+3` dan status mode telemetry.
  - Menyediakan tombol uji event non-sensitif `beta_feedback_sent` (`screen_name: 'home'`) dan uji *non-fatal error* Crashlytics beserta riwayat telemetry tersanitasi.
- **`lib/pages/search_notes_page.dart`**:
  - Menambahkan tombol navigasi ke `BetaTelemetryPage` dan mencatat event non-sensitif `note_created` serta `notes_synced`.

### 3.3. Hasil Verifikasi Kualitas
| Pemeriksaan | Hasil |
|---|---|
| `dart format --output=none --set-exit-if-changed .` | Lulus (34 file, 0 perubahan) |
| `flutter analyze --fatal-infos` | Lulus (`No issues found!`) |
| `flutter test` | **51/51 test passed** (termasuk 6 test baru di `test/monitoring_service_test.dart`) |
| `flutter build appbundle --release` | Lulus — `app-release.aab` (**56.2 MB**, SHA-256: `BDD0C8E02347A4407ECAF91589719796E80333AE34F44F131A4FF031C584ED78`) |

---

## 4. Refleksi Teknis (Week 14)

### 1. Bukti apa yang diperlukan sebelum memperluas distribusi beta?
Sebelum memperluas distribusi beta dari kelompok uji internal ke audiens yang lebih luas (*closed/open testing* atau produksi), diperlukan bukti objektif yang dapat ditelusuri:
1. **Kualitas Build & Kode:** Commit kandidat telah lulus seluruh quality gate otomatis (`dart format`, `flutter analyze --fatal-infos`, seluruh unit/widget/integration test) dan menghasilkan AAB release bertanda tangan yang terverifikasi checksum-nya.
2. **Stabilitas Crash & Error:** Metrik *crash-free users* dan *crash-free sessions* berada di ambang aman (misalnya >= 99,5% pada grup uji internal) serta tidak ada *fatal crash* baru pada alur inti (buka aplikasi, tambah/cari/hapus catatan, sinkronisasi).
3. **Verifikasi Perangkat Nyata & Umpan Balik Tester:** Catatan uji minimal pada beberapa perangkat/versi OS Android nyata yang memuat versi build, langkah uji, dan konfirmasi alur utama berjalan tanpa regresi UX maupun anomali performa.
4. **Kepatuhan Privasi & Signing:** Verifikasi bahwa log Crashlytics dan event Analytics tidak mengandung kredensial atau data pribadi (PII), serta aplikasi ditandatangani dengan upload keystore produksi (bukan debug key).

### 2. Bagaimana Anda memutuskan untuk menahan atau melanjutkan rilis?
Keputusan **lanjut (Go)** atau **tahan/rollback (Hold)** diambil berdasarkan gabungan sinyal telemetry, tingkat keparahan dampak, dan hasil reproduksi — bukan sekadar satu angka agregat:
- **Tahan / Rollback (Hold)** apabila:
  - Ditemukan crash fatal atau *non-fatal* berulang yang memblokir alur utama pengguna (misalnya gagal membuka database SQLite, data catatan hilang, atau gagal sinkronisasi secara masif).
  - Terdeteksi kebocoran data sensitif pada log/telemetry atau kesalahan konfigurasi signing/izin berbahaya.
  - Terdapat regresi yang belum dapat direproduksi atau belum terverifikasi perbaikannya. Saat menahan rilis, dokumentasikan alasan, bukti stack trace tersanitasi, penanggung jawab, serta nomor versi perbaikan berikutnya.
- **Lanjutkan (Go)** apabila:
  - Seluruh isu kritis/blocker sudah direproduksi, diperbaiki pada commit baru dengan test regresi, dan diverifikasi ulang pada build number yang lebih tinggi.
  - Tidak ada peningkatan anomali crash maupun laporan kegagalan alur inti dari tester internal selama periode pemantauan.

### 3. Data apa yang tidak perlu dikirim ke layanan monitoring?
Layanan monitoring (Firebase Crashlytics, Firebase Analytics, maupun alat analisis log/AI) hanya boleh menerima metadata teknis non-sensitif. Data berikut **tidak boleh** dikirim:
1. **Kredensial & Rahasia:** Password, API key, JWT, Bearer/OAuth token, cookie sesi, keystore, atau konfigurasi signing.
2. **Data Pribadi (*Personally Identifiable Information / PII*):** Alamat email, nomor telepon, nama lengkap, alamat rumah, NIK/NIM, atau pengenal akun pribadi mentah.
3. **Isi Formulir & Konten Pengguna:** Judul catatan, isi catatan (`note_body`), teks pencarian mentah yang mungkin memuat informasi pribadi, atau pesan chat pengguna.
4. **Infrastruktur Privat:** URL server internal/staging, alamat IP privat (`192.168.x.x`, `10.x.x.x`, `localhost`), serta payload mentah respons/permintaan jaringan yang belum disanitasi.

---

## 5. Referensi Pendukung

- [Release Report Kandidat v1.2.0+3](docs/release-report.md)
- [Flutter: Build and release an Android app](https://docs.flutter.dev/deployment/android)
- [Google Play: Internal testing](https://support.google.com/googleplay/android-developer/answer/9845334)
- [Firebase Crashlytics for Flutter](https://firebase.google.com/docs/crashlytics/flutter/get-started)
- [Firebase Analytics for Flutter](https://firebase.google.com/docs/analytics/get-started?platform=flutter)
- [Firebase App Distribution](https://firebase.google.com/docs/app-distribution)
