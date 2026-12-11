# Week 15 – Secure Mobile Development

> **Mata Kuliah:** Pemrograman Mobile  
> **NIM:** 244107020029  
> **Minggu:** 15 | Secure Mobile Development  
> **Branch:** `feat/secure-mobile-development`  
> **Base Project:** `05-week-5-local-storage-offline-first/week5_offline_notes`  
> **Dokumen Pendukung:**
> - [Threat Model & Privacy Review](docs/threat-model.md)
> - [Security Review, Audit Dependensi & AI Challenge](docs/security-review.md)
> - [Risk Register & Mini Project Industry Challenge](docs/risk-register.md)

---

## 1. Tujuan & Ruang Lingkup

Praktikum Week 15 menempatkan keamanan sebagai properti sistem pada seluruh siklus rekayasa perangkat lunak mobile, bukan sekadar pemeriksaan akhir sebelum rilis. Ruang lingkup pengerjaan mencakup:
1. **Threat Modeling & Pemetaan OWASP Mobile Top 10 (2024)** terhadap aset nyata aplikasi `week5_offline_notes` beserta tinjauan privasi (*data minimization*, UU No. 27 Tahun 2022).
2. **Security Review Statis & Audit Rantai Pasok** pada kode Dart (`lib/`), konfigurasi platform Android (`AndroidManifest.xml`), dependensi (`flutter pub outdated`), serta workflow CI (`.github/workflows/flutter-ci.yml`).
3. **Lima Perbaikan Hardening Nyata (`SEC-001` s.d. `SEC-005`)** pada kode dan konfigurasi.
4. **Pengujian Keamanan & Uji Negatif (`test/security_hardening_test.dart`)** beserta verifikasi regresi penuh.
5. **AI Challenge dengan Verifikasi Manual**, **Risk Register**, **Mini Project Industry Challenge**, dan **Refleksi Teknis**.

---

## 2. Ringkasan Perbaikan Hardening & Verifikasi

| ID | Area Hardening | Perubahan Nyata | Bukti Verifikasi |
|----|----------------|-----------------|------------------|
| **`SEC-001`** | Kredensial & Privasi AI (`lib/ai/ai_service.dart`) | Memindahkan Gemini API key dari URL query string (`?key=...`) ke HTTP header `x-goog-api-key`, menangani HTTP 401/403 secara aman, menyamarkan pesan error fallback & prompt dengan `LogSanitizer`. | `test/ai_service_test.dart` & 4 negative tests di `test/security_hardening_test.dart` |
| **`SEC-002`** | Konfigurasi Android (`AndroidManifest.xml`, `network_security_config.xml`) | Menambahkan `android:allowBackup="false"`, `android:usesCleartextTraffic="false"`, dan trust anchor khusus `system` CA. | Inspeksi konfigurasi Android & build verification |
| **`SEC-003`** | Keamanan Jaringan & Konfigurasi (`lib/core/app_config.dart`, `lib/data/api_client.dart`) | Menghapus raw `LogInterceptor` dari release, menambahkan debug-only sanitized logger (`kDebugMode` + `developer.log`), penegakan wajib HTTPS, dan helper `buildPinnedDio` (`SecurityContext(withTrustedRoots: false)`, `badCertificateCallback => false`). | 3 security/negative tests di `test/security_hardening_test.dart` |
| **`SEC-004`** | Secure Storage & Siklus Hidup Token (`lib/core/token_store.dart`) | Membuat `TokenStore`, `SecureTokenStore` (Android Keystore AES-GCM + RSA-OAEP v11.2.0, `migrateWithBackup: false`), dan `FakeTokenStore`. | 3 unit/negative tests siklus hidup token (save, reject kosong, clear saat logout) |
| **`SEC-005`** | Binary Hardening CI (`.github/workflows/flutter-ci.yml`) | Menambahkan `--obfuscate --split-debug-info=build/symbols` pada build release APK dan AAB di GitHub Actions. | Inspeksi YAML CI & regresi test penuh |

### Hasil Pemeriksaan Otomatis Akhir
- `dart format --output=none --set-exit-if-changed .` — **Lulus** (37 file, 0 perubahan).
- `flutter analyze --fatal-infos` — **Lulus** (`No issues found!`).
- `flutter test` — **Lulus** (**61/61 test passed** — naik dari 51 menjadi 61 dengan 10 security & negative tests baru).

### Catatan Kejujuran Mengenai Bukti Visual (`screenshots/`) & Keterbatasan
Sesuai ketentuan modul (*"Jika layanan atau perangkat tertentu tidak tersedia, dokumentasikan alternatif yang digunakan beserta keterbatasannya. Jangan membuat bukti pengujian yang tidak benar-benar dilakukan."*):
- Pengujian dinamis pada perangkat Android fisik/emulator (`adb shell run-as` terhadap `shared_prefs` maupun pemindaian MobSF) tidak dijalankan pada lingkungan desktop lokal ini karena keterbatasan perangkat/emulator aktif.
- Oleh karena itu, direktori `screenshots/` tidak diisi tangkapan layar simulasi/rekayasa; verifikasi dilakukan secara nyata melalui audit statis, pemeriksaan kode paket (`flutter_secure_storage` v11.2.0), `flutter pub outdated`, `flutter analyze --fatal-infos`, dan 61 automated tests (termasuk 10 uji negatif keamanan), sedangkan pengujian perangkat fisik dicatat sebagai risiko sisa terjadwal (`RSK-006`) di [docs/risk-register.md](docs/risk-register.md).

---

## 3. Refleksi Teknis (Week 15)

### 1. Risiko keamanan apa yang paling berdampak pada aplikasi Anda dan mengapa?
Risiko paling berdampak adalah **kebocoran kredensial API key dan data sesi/log (`SEC-001` & `SEC-003` — OWASP M1, M6)** serta **konfigurasi backup & cleartext Android (`SEC-002` — OWASP M5, M8)**. Mengirim API key di URL query string (`?key=...`) sekaligus mencetak error mentah `$e` ke UI chat dan mengaktifkan `LogInterceptor` secara permanen pada build release dapat langsung mengekspos kredensial pengguna ke logcat, proxy jaringan, atau tangkapan layar. Sekali API key bocor, pihak tidak berwenang dapat menyalahgunakan kuota/biaya akun pengguna tanpa perlu menembus enkripsi perangkat.

### 2. Kontrol mana yang gagal atau belum ada, dan bagaimana Anda memprioritaskan perbaikannya?
Sebelum hardening, kontrol yang belum ada meliputi: (a) pemindahan API key dari URL query ke HTTP header + redaksi pesan error fallback, (b) `allowBackup="false"`, `usesCleartextTraffic="false"`, dan `network_security_config.xml`, (c) pembatasan logging jaringan hanya pada `kDebugMode` dengan sanitasi + penegakan HTTPS/pinning helper, (d) abstraksi `TokenStore` yang teruji, serta (e) `--obfuscate --split-debug-info` di CI. Prioritas perbaikan ditentukan berdasarkan matriks *likelihood × impact*: celah berdampak tinggi yang langsung mencegah kebocoran kredensial dan lalu lintas cleartext (`SEC-001`, `SEC-002`, `SEC-003`) diperbaiki dan diuji negatif lebih dahulu, baru diikuti penguatan abstraksi penyimpanan (`SEC-004`) dan obfuscation binary (`SEC-005`).

### 3. Bagian mana dari hasil AI yang Anda tolak setelah verifikasi, dan apa alasannya?
Ada dua rekomendasi umum yang ditolak setelah verifikasi manual:
1. **Penggunaan `AndroidOptions(encryptedSharedPreferences: true)` pada `FlutterSecureStorage`:** Setelah memeriksa langsung definisi kelas `AndroidOptions` pada paket terpasang (`flutter_secure_storage` **v11.2.0** di `lib/options/android_options.dart`), parameter `encryptedSharedPreferences` ternyata **sudah dihapus** dan digantikan enkripsi bawaan `RSA_ECB_OAEPwithSHA_256andMGF1Padding` + `AES_GCM_NoPadding`. Menerima saran AI mentah-mentah akan menyebabkan compile error. Sebagai gantinya, kita memakai `AndroidOptions(resetOnError: true, migrateWithBackup: false)`.
2. **Memaksa *certificate pinning* langsung pada endpoint pihak ketiga (`jsonplaceholder.typicode.com` dan `googleapis.com`):** Ditolak karena siklus rotasi sertifikat domain pihak ketiga berada di luar kendali pengembang, sehingga berisiko tinggi memutus seluruh pengguna saat sertifikat dirotasi. Sebagai gantinya, kita menyediakan `buildPinnedDio` khusus untuk backend yang dikendalikan sendiri sambil tetap menegakkan TLS + system CA trust store pada seluruh komunikasi.

### 4. Risiko sisa apa yang Anda terima, dan dengan justifikasi apa?
Tiga risiko sisa yang diterima secara sadar dan terdokumentasi pada [docs/risk-register.md](docs/risk-register.md):
1. **SQLite lokal (`offline_notes.db`) tanpa enkripsi SQLCipher (`RSK-004`):** Diterima karena catatan aplikasi bersifat non-rahasia (catatan belajar), sudah dilindungi sandbox OS + `allowBackup="false"`, sementara SQLCipher menambah ukuran binary dan kompleksitas migrasi lintas platform (Android/Windows/Web).
2. **Tidak mem-pin sertifikat domain pihak ketiga (`RSK-005`):** Diterima untuk menghindari *outage* operasional akibat rotasi sertifikat pihak ketiga yang tidak terkendali, dengan kompensasi `usesCleartextTraffic="false"` dan trust anchor khusus CA sistem.
3. **Belum mengaktifkan `FLAG_SECURE` tingkat Activity secara global (`RSK-007`):** Diterima sementara pada fase uji internal karena input API key sudah menggunakan `obscureText`, dan penerapan `FLAG_SECURE` selektif dijadwalkan sebelum distribusi publik agar tidak menghambat dokumentasi uji beta.

---

## 4. Referensi Pendukung

- [OWASP Mobile Top 10 (2024)](https://owasp.org/www-project-mobile-top-10/)
- [OWASP MASVS](https://mas.owasp.org/MASVS/) & [OWASP MASTG](https://mas.owasp.org/MASTG/)
- [Flutter: Security](https://docs.flutter.dev/security)
- [flutter_secure_storage](https://pub.dev/packages/flutter_secure_storage)
- [Android: Network security configuration](https://developer.android.com/privacy-and-security/security-config)
- [UU No. 27 Tahun 2022 tentang Pelindungan Data Pribadi](https://peraturan.bpk.go.id/Details/229798/uu-no-27-tahun-2022)
