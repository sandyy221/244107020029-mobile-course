# Threat Model & Privacy Review — `week5_offline_notes` (Week 15)

> **Mata Kuliah:** Pemrograman Mobile — Week 15 (Secure Mobile Development)  
> **NIM:** 244107020029  
> **Project:** `05-week-5-local-storage-offline-first/week5_offline_notes`  
> **Versi Kandidat:** `v1.2.0+3`  
> **Referensi Kerangka Kerja:** OWASP Mobile Top 10 (2024), OWASP MASVS, UU No. 27 Tahun 2022 (UU PDP)

---

## 1. Empat Pertanyaan Dasar Threat Modeling

1. **Apa yang dilindungi (Aset)?**
   - Kredensial API Gemini milik pengguna (`ai_api_key`) serta token sesi autentikasi (`access_token`, `refresh_token`).
   - Data catatan lokal pada database SQLite (`offline_notes.db`) dan riwayat percakapan asisten AI.
   - Integritas komunikasi jaringan menuju endpoint REST API dan layanan Gemini API.
   - Privasi log aplikasi, telemetry Firebase Crashlytics/Analytics, serta integritas binary rilis APK/AAB dan signing keystore.
2. **Siapa yang berpotensi menyalahgunakan (Aktor Ancaman)?**
   - Penyerang dengan akses fisik ke perangkat yang hilang/tidak terkunci atau perangkat yang di-*root*/*jailbreak*.
   - Penyerang jaringan (*Man-in-the-Middle / MITM*) pada Wi-Fi publik yang mencoba mencegat atau memodifikasi lalu lintas HTTP/TLS.
   - Pihak tidak berwenang yang melakukan *reverse engineering* pada binary APK/AAB atau membaca log perangkat (*logcat*) / backup ADB.
   - Kompromi rantai pasok melalui dependensi pihak ketiga yang usang atau tidak terpelihara.
3. **Bagaimana jalur serangannya (*Attack Surface*)?**
   - Penyimpanan lokal (`SharedPreferences`, SQLite, ADB/cloud backup).
   - Jaringan (cleartext HTTP, API key di query string URL, CA palsu/MITM).
   - Saluran kebocoran sekunder (verbose `LogInterceptor`, pesan error mentah di UI, log Crashlytics/Analytics, prompt AI yang mengandung PII).
   - Build & distribusi (binary tanpa obfuscation, keystore/secrets ter-commit di Git, dependensi usang).
4. **Kontrol apa yang tersedia?**
   - `FlutterSecureStorage` (Android Keystore AES-GCM + RSA-OAEP, `migrateWithBackup: false`) melalui abstraksi `TokenStore` & `AiService`.
   - `AndroidManifest.xml` (`allowBackup="false"`, `usesCleartextTraffic="false"`) + `network_security_config.xml` (trust system CA only).
   - HTTPS enforcement, `buildPinnedDio` (`SecurityContext(withTrustedRoots: false)` + `badCertificateCallback => false`), header `x-goog-api-key`.
   - `LogSanitizer` untuk sanitasi teks log/prompt/error & pemblokiran key sensitif, serta debug-only sanitized network logging.
   - Obfuscation `--obfuscate --split-debug-info=build/symbols` pada pipeline CI dan `.gitignore` untuk `key.properties` / `*.jks`.

---

## 2. Inventaris Aset & Matriks Ancaman Awal

| No | Aset Aplikasi | Klasifikasi Data | Ancaman Relevan & Jalur Serangan | Pemetaan OWASP (2024) | Kontrol Sebelum Hardening | Risiko Awal |
|:--:|---------------|------------------|----------------------------------|-----------------------|---------------------------|:-----------:|
| 1 | **Gemini API Key (`ai_api_key`)** | **Terbatas** | Key dikirim lewat URL query string (`?key=...`) sehingga dapat terekam di proxy/exception dan bocor ke UI chat saat jaringan error | M1, M6 | Tersimpan di `FlutterSecureStorage` default, namun dikirim lewat query string & error mentah dicetak ke UI | **Tinggi** |
| 2 | **Token Sesi (`access_token`, `refresh_token`)** | **Terbatas** | Penyimpanan tidak terisolasi atau tidak terhapus bersih saat logout; risiko pencurian sesi jika disimpan di `SharedPreferences` | M1, M3, M9 | Belum memiliki abstraksi `TokenStore` teruji dengan konfigurasi opsi Android v11 eksplisit | **Tinggi** |
| 3 | **Lalu Lintas REST API & Gemini API** | **Konfidensial** | Intersepsi MITM, downgrade ke HTTP cleartext, atau penyadapan header/payload dari verbose `LogInterceptor` di build release | M5, M6, M8 | `Dio` menggunakan HTTPS namun `LogInterceptor` aktif permanen, tanpa `network_security_config`, tanpa helper pinning | **Tinggi** |
| 4 | **Database SQLite Lokal (`offline_notes.db`) & `SharedPreferences`** | **Konfidensial / Internal** | Ekstraksi data melalui Android Auto Backup / ADB backup (`allowBackup` default `true`) atau akses perangkat *rooted* | M8, M9 | `SharedPreferences` hanya menyimpan `dark_mode` & `last_opened_at` (non-sensitif), tetapi `allowBackup` belum dimatikan | **Sedang** |
| 5 | **Telemetry (Crashlytics, Analytics) & Prompt AI** | **Konfidensial** | PII (email, nomor HP, isi catatan, token) ikut terkirim ke Analytics/Crashlytics atau layanan LLM pihak ketiga | M6 | `LogSanitizer` aktif di monitoring (Week 14), tetapi `AiService.sanitizePrompt` baru menyaring nomor `08...` | **Sedang** |
| 6 | **Binary Rilis (APK/AAB) & Signing Keystore** | **Terbatas (Keystore) / Publik (Binary)** | Decompilation/analisis simbol Dart pada APK/AAB release tanpa obfuscation; kebocoran keystore/dependensi usang | M2, M7, M8 | `.gitignore` melindungi `key.properties` & `*.jks` (Week 14), namun CI belum menerapkan `--obfuscate --split-debug-info` | **Sedang** |

---

## 3. Pemetaan OWASP Mobile Top 10 (2024)

| Kode | Kategori OWASP 2024 | Kondisi pada `week5_offline_notes` | Status Kontrol (Pasca Week 15) |
|:----:|---------------------|--------------------------------------|--------------------------------|
| **M1** | Improper Credential Usage | API key tidak hardcoded; dipindahkan dari URL query ke header `x-goog-api-key`; `TokenStore` terisolasi | **Dimitigasi** (`SEC-001`, `SEC-004`) |
| **M2** | Inadequate Supply Chain Security | Audit dependensi dijalankan (`flutter pub outdated`), lockfile `pubspec.lock` terkunci di Git | **Dipantau** (lihat `security-review.md`) |
| **M3** | Insecure Authentication / Authorization | Aplikasi bersifat offline-first tanpa backend auth produksi; `TokenStore` menyiapkan siklus hidup token & uji negatif 401/403 | **Siap & Didokumentasikan** (otorisasi wajib di server saat backend aktif) |
| **M4** | Insufficient Input / Output Validation | Validasi panjang & kebersihan input catatan (`NoteValidator`, batas 100/1000 karakter) + sanitasi prompt AI | **Dimitigasi** (validasi server tetap wajib jika sinkronisasi backend produksi diaktifkan) |
| **M5** | Insecure Communication | `usesCleartextTraffic="false"`, `network_security_config.xml`, wajib HTTPS pada `buildSecureDio`, tersedia `buildPinnedDio` | **Dimitigasi** (`SEC-002`, `SEC-003`) |
| **M6** | Inadequate Privacy Controls | `LogSanitizer` pada telemetry, prompt AI, dan pesan error; `LogInterceptor` mentah dihapus dari release | **Dimitigasi** (`SEC-001`, `SEC-003`) |
| **M7** | Insufficient Binary Protections | Flag `--obfuscate --split-debug-info=build/symbols` ditambahkan ke pipeline build APK/AAB di GitHub Actions | **Dimitigasi** (`SEC-005`) |
| **M8** | Security Misconfiguration | `allowBackup="false"`, `usesCleartextTraffic="false"`, hanya `MainActivity` yang `exported="true"` (wajib launcher) | **Dimitigasi** (`SEC-002`) |
| **M9** | Insecure Data Storage | Kredensial menggunakan `FlutterSecureStorage` (AES-GCM + RSA-OAEP); `SharedPreferences` khusus preferensi tema non-sensitif | **Dimitigasi** (`SEC-004`; risiko sisa SQLite dicatat di `risk-register.md`) |
| **M10** | Insufficient Cryptography | Tidak ada kriptografi buatan sendiri; mengandalkan Android Keystore/Keychain bawaan OS & TLS standar | **Terkendali** |

---

## 4. Tinjauan Privasi & Data Minimization (UU No. 27 Tahun 2022)

Selaras dengan prinsip **Pelindungan Data Pribadi (UU PDP)** — tujuan terbatas, transparansi, persetujuan, retensi, dan keamanan:
1. **Minimalisasi Data:** Aplikasi tidak meminta login wajib, lokasi GPS, kontak, kamera, ataupun pengenal pribadi (NIK/email/nomor HP) untuk fitur catatan inti.
2. **Pemisahan Klasifikasi Penyimpanan:**
   - *Internal non-sensitif* (`dark_mode`, `last_opened_at`) → `SharedPreferences`.
   - *Terbatas* (`ai_api_key`, `access_token`, `refresh_token`) → `FlutterSecureStorage` (Keystore/Keychain, `migrateWithBackup: false`).
   - *Konfidensial* (`notes` di SQLite) → lokal di sandbox aplikasi dengan `allowBackup="false"`.
3. **Pencegahan Kebocoran Saluran Sekunder:**
   - Parameter event Analytics (`beta_feedback_sent`, `note_created`, `notes_synced`) tidak pernah menyertakan judul/isi catatan, email, atau user ID.
   - Logging jaringan hanya berjalan pada `kDebugMode` via `developer.log` yang sudah disanitasi `LogSanitizer`.
   - Pengguna dapat menghapus Gemini API Key kapan saja melalui dialog pengaturan AI (`clearApiKey()`), dan `TokenStore.clear()` membersihkan seluruh token saat logout.
