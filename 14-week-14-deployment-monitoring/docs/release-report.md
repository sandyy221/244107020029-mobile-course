# Release Report — Kandidat Beta `v1.2.0+3` (`week5_offline_notes`)

> **Tanggal Laporan:** 11 Desember 2026  
> **Mata Kuliah:** Pemrograman Mobile — Week 14 (Deployment & Monitoring)  
> **NIM:** 244107020029  
> **Branch Kandidat:** `feat/deployment-monitoring`  
> **Project Flutter:** `05-week-5-local-storage-offline-first/week5_offline_notes`  
> **Kandidat Rilis:** `versionName: 1.2.0` | `versionCode: 3` (`1.2.0+3`)

---

## 1. Identitas Kandidat Rilis & Riwayat Commit

Kandidat rilis `v1.2.0+3` disusun secara bertahap dengan atomic Conventional Commits di atas baseline `develop` (merge Week 13 CI/CD `766b3b5`):

| Urutan | Commit SHA | Deskripsi Perubahan |
|:------:|:----------:|---------------------|
| 1 | `ca1c025` | `chore(release): siapkan kandidat rilis v1.2.0+3, konfigurasi signing gradle, dan build AAB` |
| 2 | `d3761a2` | `feat(monitoring): tambahkan Firebase Crashlytics, Analytics, dan LogSanitizer dengan graceful fallback` |
| 3 | `678d64d` | `feat(telemetry): tambahkan halaman uji beta telemetry, event non-sensitif, dan 6 test monitoring` |

### Catatan Rilis (*Release Notes*) `v1.2.0+3`
- **Baru:** Integrasi `firebase_core` (`5.2.0`), `firebase_crashlytics` (`6.1.0`), dan `firebase_analytics` (`13.1.0`) melalui layanan `MonitoringService` dengan *graceful fallback*.
- **Baru:** Utilitas `LogSanitizer` untuk menyamarkan email, nomor telepon, JWT/Bearer token, API key, secret key-value, serta URL privat, dan memblokir parameter sensitif (`email`, `password`, `token`, `note_body`, `user_id`, dll.).
- **Baru:** Halaman **Diagnostik & Beta Telemetry** (`BetaTelemetryPage`) untuk memicu event non-sensitif `beta_feedback_sent` dan uji *non-fatal error* Crashlytics secara terkontrol.
- **Perbaikan Build:** Konfigurasi signing `android/key.properties` opsional dengan `.gitignore` ketat, serta perbaikan `android/gradle.properties` (`kotlin.incremental=false`, `-Xmx2G -XX:MaxMetaspaceSize=512m`) agar build AAB release stabil di lingkungan Windows lintas drive (`C:\` vs `D:\`) dan runner CI.
- **Batasan Saat Ini:** Signing keystore produksi dan berkas konfigurasi Firebase (`google-services.json` / `firebase_options.dart`) belum terhubung ke akun Google Play Console / Firebase Console produksi pada lingkungan praktikum lokal (dijelaskan transparan pada Bagian 3).

---

## 2. Hasil Pemeriksaan Pra-Rilis & Artefak Build

Seluruh rangkaian pemeriksaan yang dipersyaratkan modul Week 14 telah dijalankan pada kandidat rilis `v1.2.0+3`:

| Pemeriksaan | Perintah | Status | Hasil Nyata |
|-------------|----------|:------:|-------------|
| Resolusi Dependensi | `flutter pub get` | **LULUS** | Seluruh dependensi termasuk FlutterFire terselesaikan tanpa konflik |
| Pemeriksaan Format | `dart format --output=none --set-exit-if-changed .` | **LULUS** | 34 file diperiksa, 0 perubahan |
| Analisis Statis | `flutter analyze --fatal-infos` | **LULUS** | `No issues found!` (0 error, 0 warning, 0 info) |
| Pengujian Otomatis | `flutter test` | **LULUS** | **51/51 test passed** (45 test eksisting + 6 test baru Week 14) |
| Build AAB Release | `flutter build appbundle --release` | **LULUS** | `build/app/outputs/bundle/release/app-release.aab` (**56.2 MB**, SHA-256: `BDD0C8E02347A4407ECAF91589719796E80333AE34F44F131A4FF031C584ED78`, commit `678d64d`) |

### Catatan Keamanan Artefak
- Berkas `app-release.aab` berada di dalam direktori `build/` yang otomatis diabaikan oleh `.gitignore` dan **tidak di-commit maupun dibagikan secara publik**.
- Tidak ada berkas `.jks`, `.keystore`, `key.properties`, password, atau API key yang masuk ke repository Git.

---

## 3. Bukti Distribusi, Demonstrasi Alternatif & Keterbatasan

Sesuai ketentuan modul praktikum (*"Jika akses layanan tidak tersedia, dokumentasikan demonstrasi alternatif dan keterbatasannya. Jangan membuat bukti dashboard atau distribusi yang tidak benar-benar dilakukan."*), berikut status jujur jalur distribusi pada lingkungan praktikum ini:

| Layanan / Jalur | Status Akses | Keterangan & Keterbatasan Nyata |
|-----------------|:------------:|---------------------------------|
| **Google Play Console (Internal testing)** | **Tidak Tersedia** | Belum memiliki akun Google Play Developer berbayar untuk mengunggah AAB ke track *Internal testing* dan membuat tautan opt-in Play Store. |
| **Firebase Console / App Distribution** | **Belum Dikonfigurasi untuk `com.example.week5_offline_notes`** | CLI `firebase` dan `flutterfire` belum terpasang/login pada mesin lokal sehingga `google-services.json` khusus aplikasi ini belum digenerate dan dashboard Crashlytics/Analytics live belum menerima trafik eksternal. |
| **Demonstrasi Alternatif Privat (Digunakan)** | **Terverifikasi** | 1) Pembuatan artefak `app-release.aab` terverifikasi lokal + SHA-256 checksum.<br>2) Pipeline CI GitHub Actions (`.github/workflows/flutter-ci.yml`) menyimpan artefak privat `android-builds` (APK + AAB, retensi 7 hari) yang hanya dapat diakses anggota repository.<br>3) Verifikasi fungsional telemetry menggunakan `BetaTelemetryPage`, `InMemoryMonitoringService`, dan 6 automated unit/widget tests (`test/monitoring_service_test.dart`). |

### Langkah Aktivasi Produksi/Beta Saat Akses Tersedia
1. Pasang `firebase-tools` & `flutterfire_cli`, lalu jalankan `flutterfire configure` untuk memilih project Firebase dan menghasilkan `firebase_options.dart` + `android/app/google-services.json`.
2. Salin `android/key.properties.example` menjadi `android/key.properties` (lokal atau injeksi via GitHub Actions Secrets) dengan keystore upload asli.
3. Unggah `build/app/outputs/bundle/release/app-release.aab` ke **Google Play Console → Internal testing** atau **Firebase App Distribution** dengan daftar email tester yang diundang.

---

## 4. Hasil Uji Telemetry & Verifikasi Privasi

### 4.1. Daftar Event Analytics Non-Sensitif
| Nama Event | Pemicu | Parameter yang Dikirim | Data yang Diblokir |
|------------|--------|------------------------|---------------------|
| `beta_feedback_sent` | Tombol *Kirim Event `beta_feedback_sent`* pada `BetaTelemetryPage` | `screen_name: 'home'`, `feedback_category`, `app_version: '1.2.0+3'` | Email tester, komentar teks bebas, ID pengguna |
| `note_created` | Penambahan catatan pada `SearchNotesPage` | `screen_name: 'home'`, `has_body` (`true`/`false`) | Judul catatan (`note_title`), isi catatan (`note_body`) |
| `notes_synced` | Tombol sinkronisasi pada `SearchNotesPage` | `screen_name: 'home'`, `synced_count` | Payload catatan, kredensial API |

### 4.2. Hasil Uji Crashlytics & Sanitasi Log (Automated Verification)
Pengujian otomatis pada `test/monitoring_service_test.dart` membuktikan:
1. **`LogSanitizer.sanitizeText`** berhasil menyamarkan alamat email (`[REDACTED_EMAIL]`), nomor telepon (`[REDACTED_PHONE]`), JWT (`[REDACTED_JWT]`), Bearer token (`Bearer [REDACTED_TOKEN]`), API key (`[REDACTED_API_KEY]`), pola `password=...` (`password=[REDACTED_SECRET]`), dan URL privat (`[REDACTED_PRIVATE_URL]`).
2. **`LogSanitizer.sanitizeParameters`** membuang key sensitif (`email`, `token`, `note_body`, `user_id`), menyamarkan URL lokal dalam nilai parameter, dan memotong string > 100 karakter.
3. **`InMemoryMonitoringService`** memverifikasi struktur event `beta_feedback_sent` dan memastikan `recordNonFatalError` menyamarkan kredensial pada pesan exception maupun `reason`.
4. **Widget Test `BetaTelemetryPage`** memverifikasi bahwa tester dapat memilih kategori feedback, memicu `beta_feedback_sent`, dan memicu *non-fatal error* uji tanpa menyebabkan crash UI, serta melihat catatan tersanitasi pada daftar riwayat sesi.

---

## 5. Temuan Nyata, Analisis Dampak & Tindak Lanjut

Selama penyiapan kandidat rilis `v1.2.0+3`, ditemukan dan diselesaikan 4 masalah teknis nyata:

| ID | Temuan Nyata | Dampak | Akar Masalah | Status & Perbaikan |
|----|--------------|--------|--------------|--------------------|
| **F-01** | `IllegalArgumentException: this and base files have different roots` saat `compileReleaseKotlin` pada `shared_preferences_android` | **Blocker** — Build AAB lokal di Windows gagal | Pub cache berada di drive `C:\` sementara repository proyek di drive `D:\`, memicu kegagalan *relocatable incremental cache* Kotlin Daemon | **Selesai** (`ca1c025`) — Menambahkan `kotlin.incremental=false` pada `android/gradle.properties` |
| **F-02** | JVM Gradle Daemon crash (`Out of Memory Error`, `mmap failed`, `hs_err_pid15316.log`) saat fase R8 minification | **Blocker** — Build AAB gagal di ~95% proses | Template default `gradle.properties` meminta `-Xmx8G -XX:MaxMetaspaceSize=4G`, melebihi kapasitas memori commit sistem host | **Selesai** (`ca1c025`) — Menurunkan alokasi ke `-Xmx2G -XX:MaxMetaspaceSize=512m` dan membatasi `org.gradle.workers.max=2`; build AAB lulus |
| **F-03** | Lint warning `unnecessary_import` untuk `dart:ui` pada `monitoring_service.dart` | **Blocker CI** — `flutter analyze --fatal-infos` gagal | `PlatformDispatcher` sudah diekspor oleh `package:flutter/foundation.dart` | **Selesai** (`d3761a2`) — Menghapus import redundan `dart:ui`; `flutter analyze --fatal-infos` kembali 0 issues |
| **F-04** | Widget test `BetaTelemetryPage` gagal menemukan teks status riwayat di bawah viewport 800×600 | **Sedang** — Kegagalan test otomatis | `ListView` merender item bawah secara lazy di luar area tampak default `WidgetTester` | **Selesai** (`678d64d`) — Menggunakan `tester.ensureVisible` dan `tester.scrollUntilVisible`; seluruh **51/51 test lulus** |

---

## 6. Penggunaan AI Secara Bertanggung Jawab untuk Analisis Log

### 6.1. Contoh Log yang Disamarkan Sebelum Dianalisis AI
Sebelum meminta bantuan AI untuk menganalisis kegagalan build dan error jaringan, seluruh path pribadi, kredensial, dan host internal disamarkan terlebih dahulu menggunakan aturan `LogSanitizer`:

```text
[SANITIZED LOG — BUILD & TELEMETRY TRIAGE]
1) Gradle Daemon Crash (Build v1.2.0+3):
   Out of Memory Error (os_windows.cpp:3766)
   Native memory allocation (mmap) failed to map 1220542464 bytes. Error detail: G1 virtual space
   JVM flags: -Xmx8G -XX:MaxMetaspaceSize=4G (JRE 25.0.2, Gradle 9.3.1)
   Project path: <WORKSPACE>/android (Pub cache on separate drive)

2) Simulasi Error Telemetry Tersanitasi:
   Exception: Gagal login untuk [REDACTED_EMAIL] dengan token=[REDACTED_SECRET]
   Reason: Endpoint [REDACTED_PRIVATE_URL] gagal
```

### 6.2. Hipotesis AI & Cara Verifikasi
- **Hipotesis AI 1 (Kotlin cross-drive):** Kotlin incremental compiler gagal menghitung path relatif antar-drive (`C:\` vs `D:\`); nonaktifkan `kotlin.incremental=false`.
  - **Verifikasi:** Diterapkan pada `android/gradle.properties`, lalu diuji ulang dengan `flutter build appbundle --release` — error `Daemon compilation failed` hilang sepenuhnya.
- **Hipotesis AI 2 (JVM Heap OOM):** Flag `-Xmx8G -XX:MaxMetaspaceSize=4G` terlalu besar saat R8 berjalan bersamaan dengan worker paralel; turunkan ke `-Xmx2G -XX:MaxMetaspaceSize=512m` + `org.gradle.workers.max=2`.
  - **Verifikasi:** Diterapkan pada `android/gradle.properties`, lalu dijalankan ulang `flutter build appbundle --release` — R8 berhasil menghasilkan `mapping.txt` dan mengemas `app-release.aab` dengan exit code 0.
- **Hipotesis AI 3 (Sanitasi Log):** Pastikan parameter sensitif tidak hanya disamarkan teksnya, tetapi key berbahaya juga dibuang dari map Analytics.
  - **Verifikasi:** Diimplementasikan di `LogSanitizer.sanitizeParameters` dan dibuktikan melalui 6 unit & widget test pada `test/monitoring_service_test.dart` (semua lulus).

---

## 7. Keputusan Rilis & Langkah Berikutnya

### Keputusan Rilis: **HOLD untuk Distribusi Publik / GO Terbatas untuk Uji Internal Lokal & CI**
- **Alasan GO Terbatas:** Seluruh quality gate kode (`dart format`, `flutter analyze --fatal-infos`, **51/51 tests**), sanitasi privasi log, dan kompilasi `app-release.aab` telah lulus 100%.
- **Alasan HOLD untuk Perluasan Distribusi Beta Eksternal:**
  1. Keystore rilis produksi (`android/key.properties`) belum dikonfigurasi (build saat ini masih menggunakan fallback debug signing).
  2. Konfigurasi Firebase live (`google-services.json` / `firebase_options.dart`) dan verifikasi dashboard Crashlytics/Analytics nyata pada perangkat Android fisik belum dilakukan karena keterbatasan akses akun layanan eksternal.
  3. Pengujian *end-to-end* pada perangkat Android fisik melalui Play Console Internal Testing / Firebase App Distribution belum tercatat.

### Langkah Berikutnya (*Action Items*)
| Prioritas | Aksi | Penanggung Jawab | Target Versi |
|:---------:|------|------------------|--------------|
| P0 | Jalankan `flutterfire configure` untuk menghubungkan project Firebase asli dan verifikasi event `beta_feedback_sent` serta 1 non-fatal error muncul pada Firebase Console | Developer (NIM 244107020029) | `v1.2.1+4` |
| P0 | Buat upload keystore produksi, simpan secara aman di GitHub Actions Secrets, dan aktifkan release signing pada workflow rilis khusus | Developer / Release Manager | `v1.2.1+4` |
| P1 | Distribusikan AAB bertanda tangan ke minimal 2 perangkat Android fisik (Internal Testing / Firebase App Distribution) dan catat crash-free sessions selama 48 jam sebelum memperluas distribusi | QA / Tester Internal | `v1.2.1+4` |
| P2 | Ganti `applicationId` default `com.example.week5_offline_notes` dengan package ID unik sebelum unggahan pertama ke Google Play Console | Developer | `v1.2.1+4` |
