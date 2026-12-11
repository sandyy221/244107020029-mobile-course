# Security Review & Hardening Report — `week5_offline_notes` (Week 15)

> **Tanggal Review:** 12 Desember 2026  
> **Reviewer:** Mahasiswa NIM 244107020029 (dengan bantuan review awal AI yang diverifikasi manual)  
> **Branch:** `feat/secure-mobile-development`  
> **Ruang Lingkup:** Kode Dart (`lib/`), konfigurasi Android (`AndroidManifest.xml`, `network_security_config.xml`), dependensi (`pubspec.yaml`/`pubspec.lock`), dan pipeline CI (`.github/workflows/flutter-ci.yml`).

---

## 1. Pemeriksaan Statis Awal

### 1.1. Pemindaian Pola Sensitif di `lib/`
Perintah pemindaian pola `(api[_-]?key|secret|password|token|http://)` pada `lib/` menghasilkan:
- **0 nilai kredensial hardcoded** (tidak ditemukan API key, password, atau token mentah di kode sumber).
- **1 temuan nyata bernilai tinggi (`SEC-001`)**: `lib/ai/ai_service.dart:95` menyisipkan `apiKey` pada query string URL (`Uri.parse('$_defaultApiUrl?key=$apiKey')`).
- **False positive yang diverifikasi manual**: kemunculan kata `api_key`, `password`, `token`, `secret` pada `lib/core/log_sanitizer.dart` (pola regex & daftar blokir key) serta nama field state `hasApiKey` pada `ai_chat_page.dart` dan `ai_chat_notifier.dart`.

### 1.2. Audit Rantai Pasok Dependensi (`flutter pub outdated --no-transitive`)
Hasil pemindaian nyata pada 12 Desember 2026:

| Paket Langsung | Versi Terpasang | Versi Terbaru | Analisis & Keputusan |
|----------------|-----------------|---------------|----------------------|
| `flutter_secure_storage` | `11.2.0` | `11.2.0` | **Up-to-date** — Menggunakan Android Keystore AES-GCM + RSA-OAEP |
| `firebase_core` / `crashlytics` / `analytics` | `5.2.0` / `6.1.0` / `13.1.0` | Terbaru | **Up-to-date** |
| `dio` | `5.11.1` | `5.11.1` | **Up-to-date** — Mendukung `IOHttpClientAdapter` & `SecurityContext` |
| `http` | `1.6.0` | `1.7.0` | Minor update non-breaking; dijadwalkan pada siklus pembaruan berikutnya |
| `flutter_riverpod` | `3.4.3` | `3.5.0` | Minor update non-breaking; `pubspec.lock` dipertahankan demi stabilitas rilis |
| `shared_preferences` | `2.5.5` | `2.5.6` | Patch minor; hanya dipakai untuk preferensi tema non-sensitif |
| `sqflite` / `sqflite_common_ffi` / `sqflite_common_ffi_web` | `2.4.4` / `2.4.7` / `1.2.2` | `2.4.7` / `2.4.8` / `1.3.2` | Minor/patch update; diuji ulang saat sprint pemeliharaan berikutnya |
| `cupertino_icons` | `1.0.9` | `2.0.0` | Major update aset ikon UI (non-keamanan); tetap pada `^1.0.8` |

*Seluruh `dev_dependencies` berstatus up-to-date, dan seluruh versi terkunci eksplisit di `pubspec.lock`.*

---

## 2. Daftar Temuan Keamanan & Bukti Hardening

### `SEC-001` — API Key Dikirim via URL Query String & Error Mentah Ditampilkan di UI
| Field | Detail |
|-------|--------|
| **ID** | `SEC-001` (OWASP M1 & M6) |
| **Temuan** | `AiService.ask()` mengirim Gemini API key di URL query string (`?key=$apiKey`), `askWithFallback()` mencetak exception `$e` mentah ke pesan chat UI, dan `sanitizePrompt()` baru menyamarkan nomor `08...`. |
| **Bukti Sebelum** | `lib/ai/ai_service.dart` (lama): `final url = Uri.parse('$_defaultApiUrl?key=$apiKey');` dan `'(Layanan AI cloud sedang tidak dapat dijangkau: $e...)'`. |
| **Dampak** | API key dapat terekam di log proxy/HTTP atau muncul langsung di layar UI chat ketika `ClientException` menyertakan URL permintaan; email/token pada prompt tidak tersamarkan. |
| **Kemungkinan** | Sedang |
| **Severity** | **Tinggi** |
| **Mitigasi (Sesudah)** | Commit `352706d`: memindahkan API key ke HTTP header `x-goog-api-key`, menangani HTTP 401/403 secara eksplisit tanpa membocorkan detail respons, menyamarkan error fallback dengan `LogSanitizer.sanitizeText(e.toString())`, dan memperluas `sanitizePrompt()` memakai `LogSanitizer`. |
| **Verifikasi** | `test/ai_service_test.dart` (memastikan `queryParameters.containsKey('key') == false` dan `headers['x-goog-api-key'] == 'dummy_key_123'`) + 4 uji negatif di `test/security_hardening_test.dart` (HTTP 401, HTTP 403, exception dengan URL privat & API key, sanitasi email/Bearer/URL). |
| **Status** | **Diperbaiki** |

---

### `SEC-002` — Konfigurasi AndroidManifest Tanpa `allowBackup="false"`, `usesCleartextTraffic="false"`, & Network Security Config
| Field | Detail |
|-------|--------|
| **ID** | `SEC-002` (OWASP M5 & M8) |
| **Temuan** | Tag `<application>` di `android/app/src/main/AndroidManifest.xml` tidak menonaktifkan `allowBackup`, tidak melarang `usesCleartextTraffic`, dan belum memiliki `network_security_config.xml`. |
| **Bukti Sebelum** | `AndroidManifest.xml` (lama) hanya memiliki `android:label`, `android:name`, dan `android:icon`. |
| **Dampak** | Data SQLite lokal (`offline_notes.db`) berpotensi ikut terekspor pada backup Android; aplikasi tidak memiliki larangan tingkat OS terhadap HTTP cleartext atau sertifikat CA yang dipasang pengguna (MITM). |
| **Kemungkinan** | Sedang |
| **Severity** | **Tinggi** |
| **Mitigasi (Sesudah)** | Commit `1a1f26b`: menambahkan `android:allowBackup="false"`, `android:usesCleartextTraffic="false"`, `android:networkSecurityConfig="@xml/network_security_config"`, serta membuat `android/app/src/main/res/xml/network_security_config.xml` (`cleartextTrafficPermitted="false"`, `<certificates src="system" />`). |
| **Verifikasi** | Inspeksi manifest & XML konfigurasi, analisis statis `flutter analyze --fatal-infos` lulus; komponen `exported="true"` hanya pada `.MainActivity` (launcher wajib). |
| **Status** | **Diperbaiki** |

---

### `SEC-003` — Verbose `LogInterceptor` Aktif di Semua Build & Belum Ada Penegakan HTTPS / Pinning di `api_client.dart`
| Field | Detail |
|-------|--------|
| **ID** | `SEC-003` (OWASP M5 & M6) |
| **Temuan** | `lib/data/api_client.dart` memasang `LogInterceptor(requestHeader: true, requestBody: true, responseBody: true)` tanpa guard `kDebugMode`, hardcode `baseUrl`, dan belum menyediakan helper certificate pinning. |
| **Bukti Sebelum** | `lib/data/api_client.dart` baris 15–23 (lama): `dio.interceptors.add(LogInterceptor(requestHeader: true, ...))`. |
| **Dampak** | Header sensitif (jika ditambahkan) serta isi payload permintaan/respons tercetak mentah ke logcat pada build release. |
| **Kemungkinan** | Tinggi |
| **Severity** | **Tinggi** |
| **Mitigasi (Sesudah)** | Commit `1a1f26b`: membuat `lib/core/app_config.dart` (`String.fromEnvironment('API_BASE_URL')` + `isSecureHttpsUrl`), menghapus `LogInterceptor` mentah, menggantinya dengan debug-only sanitized logger (`if (kDebugMode)` + `developer.log` + `LogSanitizer`), memblokir URL non-HTTPS pada `buildSecureDio`, dan menambahkan `buildPinnedDio` (`SecurityContext(withTrustedRoots: false)` + `badCertificateCallback => false`). |
| **Verifikasi** | 3 unit/negative test di `test/security_hardening_test.dart`: validasi HTTPS, penolakan `http://` & ketiadaan raw `LogInterceptor`, serta penolakan bytes sertifikat kosong/tidak valid pada `buildPinnedDio`. |
| **Status** | **Diperbaiki** |

---

### `SEC-004` — Belum Ada Abstraksi `TokenStore` Teruji untuk Siklus Hidup Token Sesi
| Field | Detail |
|-------|--------|
| **ID** | `SEC-004` (OWASP M1 & M9) |
| **Temuan** | Belum tersedia lapisan abstraksi `TokenStore` (`access_token`, `refresh_token`) dengan konfigurasi `AndroidOptions` eksplisit dan implementasi `FakeTokenStore` untuk pengujian negatif siklus hidup token. |
| **Bukti Sebelum** | `AiService` langsung menginstansiasi `const FlutterSecureStorage()` tanpa opsi `migrateWithBackup: false`, dan belum ada interface `TokenStore` di `lib/core/`. |
| **Dampak** | Jika fitur autentikasi backend ditambahkan, developer berisiko menyebar pemanggilan penyimpanan atau menyimpan token di `SharedPreferences` tanpa uji pembersihan saat logout. |
| **Kemungkinan** | Sedang |
| **Severity** | **Sedang** |
| **Mitigasi (Sesudah)** | Commit `352706d`: menambahkan `lib/core/token_store.dart` (`abstract interface class TokenStore`, `SecureTokenStore`, `FakeTokenStore`, `tokenStoreProvider`) dengan `AndroidOptions(resetOnError: true, migrateWithBackup: false)` sesuai `flutter_secure_storage` v11.2.0. |
| **Verifikasi** | 3 unit/negative test di `test/security_hardening_test.dart`: siklus `save` → `read` → `clear` saat logout, penolakan token kosong/whitespace, dan verifikasi `SecureTokenStore` via mock `FlutterSecureStorage`. |
| **Status** | **Diperbaiki** |

---

### `SEC-005` — Build Release CI Tanpa Obfuscation & Split Debug Info
| Field | Detail |
|-------|--------|
| **ID** | `SEC-005` (OWASP M7) |
| **Temuan** | Workflow `.github/workflows/flutter-ci.yml` menjalankan `flutter build apk --release` dan `flutter build appbundle --release` tanpa `--obfuscate` maupun `--split-debug-info`. |
| **Bukti Sebelum** | `.github/workflows/flutter-ci.yml` baris 55–59 (lama). |
| **Dampak** | Simbol fungsi/kelas Dart di dalam `libapp.so` tetap terbaca jelas jika binary APK/AAB dianalisis oleh pihak eksternal. |
| **Kemungkinan** | Sedang |
| **Severity** | **Sedang** |
| **Mitigasi (Sesudah)** | Commit `1a1f26b`: memperbarui perintah build release di `.github/workflows/flutter-ci.yml` menjadi `--obfuscate --split-debug-info=build/symbols` (direktori `build/` diabaikan Git dan simbol disimpan terpisah untuk de-obfuscation stack trace Crashlytics). |
| **Verifikasi** | Inspeksi YAML workflow; `flutter analyze --fatal-infos` dan 61/61 test tetap lulus tanpa regresi. |
| **Status** | **Diperbaiki** |

---

## 3. AI Challenge: Review Keamanan dengan Verifikasi Manual

### 3.1. Prompt yang Digunakan (Konteks Tersanitasi)
```text
Peran: reviewer keamanan aplikasi mobile.
Konteks: aplikasi Flutter, penyimpanan lokal SQLite + FlutterSecureStorage, Dio, integrasi Gemini API.
Tugas: petakan potongan kode berikut ke OWASP Mobile Top 10 (2024).
Untuk setiap temuan, berikan: kategori, alasan, dampak, bukti yang perlu diperiksa,
dan langkah verifikasi. Tandai ketidakpastian. Jangan mengarang API atau perilaku paket.

Kode (sudah disamarkan):
- Potongan AndroidManifest.xml (tanpa package produksi)
- Potongan api_client.dart (baseUrl publik)
- Potongan ai_service.dart (tanpa API key asli)
```

### 3.2. AI Verification Checklist & Koreksi Manual
| Pertanyaan Checklist | Hasil Verifikasi Manual |
|----------------------|-------------------------|
| Apakah temuan merujuk kode yang benar-benar ada pada versi saat ini? | **Ya** — `LogInterceptor` di `api_client.dart`, `?key=$apiKey` di `ai_service.dart`, dan absennya `allowBackup="false"` di `AndroidManifest.xml` terkonfirmasi langsung pada baris kode aktual. |
| Apakah ada *false positive* akibat konteks tidak lengkap? | **Ya** — Pemindaian regex menandai `log_sanitizer.dart` dan variabel boolean `hasApiKey`; keduanya diverifikasi aman (bukan kebocoran secret). |
| Apakah ada *false negative* yang tidak disebutkan AI pada potongan awal? | **Ya** — `askWithFallback()` menampilkan `$e` mentah ke UI chat yang dapat mengekspos URL/pesan exception internal, dan workflow CI belum memiliki `--obfuscate --split-debug-info`. Keduanya ditambahkan sebagai temuan dan diperbaiki. |
| **Apakah rekomendasi masih berlaku untuk versi paket yang digunakan?** | **DITOLAK SEBAGIAN (Temuan Penting!)** — Saran standar AI/contoh lama merekomendasikan `AndroidOptions(encryptedSharedPreferences: true)` untuk `flutter_secure_storage`. Setelah memverifikasi source code paket terpasang (`flutter_secure_storage` **v11.2.0**, `lib/options/android_options.dart`), parameter `encryptedSharedPreferences` **sudah dihapus** dan diganti enkripsi bawaan `RSA_ECB_OAEPwithSHA_256andMGF1Padding` + `AES_GCM_NoPadding`! Rekomendasi lama ditolak dan diganti dengan `AndroidOptions(resetOnError: true, migrateWithBackup: false)`. |
| Apakah perbaikan berpotensi menimbulkan risiko baru? | **Ya, diantisipasi** — Menerapkan certificate pinning langsung pada domain pihak ketiga (`jsonplaceholder.typicode.com` atau `googleapis.com`) berisiko memutus akses pengguna saat pihak ketiga merotasi sertifikat. Maka `buildPinnedDio` disediakan sebagai helper siap pakai khusus backend yang dikendalikan sendiri, tidak dipaksa ke domain pihak ketiga. |
| Apakah tersedia test / bukti verifikasi? | **Ya** — Total **61/61 test lulus** (termasuk 10 security & negative tests baru di `test/security_hardening_test.dart`), `dart format` 0 perubahan, `flutter analyze --fatal-infos` 0 issues. |

### 3.3. Ringkasan Refactoring Challenge (`SEC-001`)
1. **Temuan prioritas tinggi terpilih:** `SEC-001` — Gemini API key dikirim melalui query parameter URL (`?key=$apiKey`) dan exception mentah dicetak ke UI chat.
2. **Refactoring yang dilakukan:** Memindahkan API key ke HTTP header `x-goog-api-key`, menangani respons `401`/`403` secara spesifik tanpa mencetak body mentah, serta menyamarkan error fallback dan prompt menggunakan `LogSanitizer.sanitizeText`.
3. **Bukti verifikasi:** Pembaruan assertion pada `test/ai_service_test.dart` serta 4 uji negatif di `test/security_hardening_test.dart` — seluruh 61 pengujian lulus 100%.
