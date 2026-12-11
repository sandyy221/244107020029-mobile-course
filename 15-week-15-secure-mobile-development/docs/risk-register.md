# Risk Register & Mini Project Industry Challenge (Week 15)

> **Project:** `week5_offline_notes` (`v1.2.0+3`)  
> **Tanggal Pembaruan:** 12 Desember 2026  
> **NIM:** 244107020029

---

## 1. Risk Register (Risiko Sisa & Keputusan Penerimaan Risiko)

| ID | Deskripsi Risiko | Kategori OWASP | Tingkat Risiko Awal | Kontrol Diterapkan | Risiko Sisa | Status & Keputusan | Justifikasi Keputusan |
|----|------------------|----------------|:-------------------:|--------------------|:-----------:|--------------------|-----------------------|
| **RSK-001** | Kebocoran Gemini API key lewat URL query string / pesan error UI | M1, M6 | Tinggi | Header `x-goog-api-key`, `LogSanitizer` pada error fallback & prompt | Rendah | **Diperbaiki** | Terverifikasi oleh `ai_service_test.dart` dan `security_hardening_test.dart`. |
| **RSK-002** | Kebocoran data lokal via Android backup & lalu lintas HTTP cleartext | M5, M8 | Tinggi | `allowBackup="false"`, `usesCleartextTraffic="false"`, `network_security_config.xml` | Rendah | **Diperbaiki** | Perlindungan tingkat OS aktif pada AndroidManifest & network config. |
| **RSK-003** | Kebocoran header/payload jaringan lewat `LogInterceptor` di release | M6, M8 | Tinggi | Debug-only sanitized logger (`kDebugMode` + `LogSanitizer`), raw `LogInterceptor` dihapus | Sangat Rendah | **Diperbaiki** | Terverifikasi melalui unit test `buildSecureDio`. |
| **RSK-004** | Database SQLite lokal (`offline_notes.db`) tidak dienkripsi penuh dengan SQLCipher | M9 | Sedang | `allowBackup="false"`, sandbox OS Android/iOS, data sensitif/kredensial dipisahkan ke `FlutterSecureStorage` | Rendah–Sedang | **Diterima Secara Sadar** | Catatan aplikasi ini dirancang sebagai catatan belajar/kuliah non-rahasia (bukan data medis/keuangan). Menambahkan SQLCipher menambah ukuran binary native signifikan, kompleksitas migrasi lintas platform (Android/Windows/Web WASM), dan risiko kehilangan data jika kunci gagal dimigrasi. Mitigasi lanjutan: edukasi pengguna agar tidak menyimpan password/NIK di catatan biasa. |
| **RSK-005** | Certificate pinning tidak diaktifkan pada endpoint pihak ketiga (`jsonplaceholder.typicode.com` & `googleapis.com`) | M5 | Sedang | TLS penuh dengan trust store CA sistem (`network_security_config.xml`), `badCertificateCallback => false`, dan helper `buildPinnedDio` tersedia untuk backend sendiri | Rendah | **Diterima Secara Sadar** | Sesuai praktik terbaik OWASP & modul Week 15, mem-pin sertifikat domain pihak ketiga yang siklus rotasinya di luar kendali pengembang berisiko tinggi menyebabkan *total outage* saat sertifikat berganti. Pinning hanya diterapkan pada backend milik sendiri dengan *backup pin* dan prosedur rotasi. |
| **RSK-006** | Pengujian dinamis perangkat fisik (`adb run-as` pada debug build, perangkat *rooted*, pemindaian statis MobSF) belum dijalankan pada lingkungan lab ini | M7, M8, M9 | Sedang | Verifikasi statis manual, 61 automated unit/widget/negative tests, hardening konfigurasi & CI obfuscation | Sedang | **Terbuka — Dijadwalkan** | Keterbatasan perangkat fisik Android/emulator dan server MobSF pada lingkungan pengerjaan lokal. Dijadwalkan dieksekusi pada tahap QA perangkat fisik sebelum rilis produksi publik (sejalan dengan status *HOLD* pada `Week 14 release-report.md`). |
| **RSK-007** | Layar sensitif (dialog input API key) belum menerapkan `FLAG_SECURE` tingkat Activity Android | M6 | Rendah | Input API key menggunakan `obscureText` di UI dan langsung disimpan ke `FlutterSecureStorage` | Rendah | **Diterima Sementara** | Risiko utama adalah tangkapan layar/screen recording saat pengguna mengetik API key. Karena aplikasi belum memasuki distribusi publik dan input sudah disamarkan, penerapan `FLAG_SECURE` selektif dijadwalkan pada iterasi rilis produksi berikutnya agar tidak menghambat pembuatan tangkapan layar dokumentasi uji internal. |

---

## 2. Mini Project / Industry Challenge: Security Review Aplikasi Layanan Akademik & Presensi Kampus

### Konteks Skenario
Aplikasi mobile **SIAKAD & Presensi Kampus** berbasis Flutter yang digunakan mahasiswa dan dosen untuk login SSO, presensi kelas berbasis QR/lokasi, melihat KRS/KHS, serta mengakses jadwal kuliah.

### 2.1. Tiga Aset Paling Kritis & Ancaman Relevan
1. **Token Sesi SSO (Access Token & Refresh Token — Klasifikasi: Terbatas)**
   - *Ancaman:* Pencurian token dari penyimpanan tidak aman (`SharedPreferences`), *replay attack*, atau penyadapan di Wi-Fi kampus (OWASP M1, M5, M9) yang memungkinkan penyerang mengambil alih akun mahasiswa/dosen untuk mengubah KRS atau memalsukan presensi.
2. **Data Akademik & Identitas Pribadi Mahasiswa (NIM, Nilai/KHS, Transkrip — Klasifikasi: Konfidensial, dilindungi UU PDP)**
   - *Ancaman:* *Insecure Direct Object Reference (IDOR)* pada endpoint `/api/students/{nim}/grades` (OWASP M3), kebocoran via backup Android atau cache HTTP lokal (OWASP M8, M9), dan kebocoran PII ke Crashlytics/Analytics (OWASP M6).
3. **Integritas Endpoint & Bukti Presensi Kelas (Aksi Bernilai Tinggi)**
   - *Ancaman:* Manipulasi permintaan presensi dari klien yang dimodifikasi (*tampering*, *mock GPS*, pengiriman ulang QR code lama) karena server terlalu memercayai payload klien (OWASP M3, M4, M7).

### 2.2. Dua Kontrol Wajib Diterapkan vs Dua Risiko yang Diterima Secara Sadar

#### Kontrol Wajib (Non-Negotiable):
1. **Otorisasi Server-Side Ketat + Siklus Hidup Token Terenkripsi (`TokenStore` via Keystore/Keychain + Short-Lived JWT & Token Rotation):**
   - Server wajib memverifikasi kepemilikan resource berdasarkan `sub`/identitas dari JWT yang valid (bukan parameter `nim` dari body/URL klien) untuk menutup celah IDOR, serta menerapkan QR token dinamis berumur pendek (< 60 detik) yang divalidasi di server.
   - Klien menyimpan refresh token hanya di `FlutterSecureStorage` (`migrateWithBackup: false`) dan memanggil endpoint `/logout` untuk mencabut sesi di server sekaligus menghapus token lokal.
2. **Keamanan Transport & Hardening Platform (`HTTPS/TLS` + `network_security_config` + `allowBackup="false"` + Sanitasi Log):**
   - Menolak seluruh cleartext HTTP, hanya memercayai system CA, menonaktifkan verbose HTTP logging pada release, menerapkan `LogSanitizer` sebelum mengirim telemetry, dan membangun rilis dengan `--obfuscate --split-debug-info`.

#### Risiko yang Diterima Secara Sadar (dengan Justifikasi):
1. **Tidak Menerapkan Pemblokiran Keras (*Hard Block*) Perangkat Rooted/Jailbroken pada Rilis Awal:**
   - *Justifikasi:* Deteksi root di sisi klien mudah dilewati (*bypassable* dengan Magisk/Frida) dan sering menghasilkan *false positive* pada ROM kustom mahasiswa yang sah. Daripada memblokir mahasiswa mengikuti presensi (dampak kegunaan tinggi), keamanan integritas presensi dipusatkan pada validasi server (QR dinamis berumur pendek, jendela waktu kelas, audit anomali IP/perangkat).
2. **Tidak Mem-pin Sertifikat SSL secara Hardcoded pada Rilis Pilot Semester Pertama:**
   - *Justifikasi:* Infrastruktur kampus dikelola lintas unit TI yang jadwal rotasi sertifikat TLS-nya belum terintegrasi dengan jadwal rilis Play Store. Memaksa pinning tanpa *backup pin* otomatis dan tim operasional 24/7 berisiko tinggi melumpuhkan presensi ribuan mahasiswa saat sertifikat diperbarui. TLS standar dengan `network_security_config` (system CA only) dipilih terlebih dahulu, sedangkan pinning dijadwalkan setelah otomasi rotasi sertifikat tersedia.

### 2.3. Rencana Verifikasi dalam 1 Sprint (2 Minggu / 10 Hari Kerja)
| Hari | Aktivitas Verifikasi | Output / Kriteria Lulus |
|------|----------------------|-------------------------|
| Hari 1–2 | Audit statis & konfigurasi (`flutter analyze --fatal-infos`, grep secret, audit `AndroidManifest.xml`, `pubspec.lock`, CI obfuscation) | 0 hardcoded secret, `allowBackup="false"`, `usesCleartextTraffic="false"` |
| Hari 3–4 | Pembuatan & eksekusi unit/widget negative tests (`TokenStore`, respons 401/403, refresh gagal, logout revoke, `LogSanitizer`) | 100% negative tests & regression tests lulus di CI |
| Hari 5–6 | Uji otorisasi API di lingkungan staging (skenario IDOR lintas akun uji A mengakses KHS akun uji B, replay QR presensi kedaluwarsa) | Server mengembalikan HTTP 403/400 secara konsisten |
| Hari 7–8 | Uji dinamis pada perangkat/emulator uji (`adb run-as` inspeksi `shared_prefs`, uji proxy MITM dengan user CA ditolak, uji build release ter-obfuscate) | Token tidak muncul di plaintext, user CA ditolak OS, fitur inti tidak rusak setelah obfuscation |
| Hari 9–10 | Triage temuan, perbaikan blocker, pembaruan `risk-register.md`, dan *sign-off* rilis beta terbatas | Tidak ada temuan *Critical/High* terbuka; risiko sisa terdokumentasi dan disetujui pemilik produk |

### 2.4. Analisis Trade-Off: Keamanan vs Kegunaan vs Jadwal
- **Keamanan vs Kegunaan (*Usability*):** Mengaktifkan biometrik per operasi (`requireBiometricsPerOperation: true`) atau memblokir perangkat modifikasi meningkatkan perlindungan lokal, tetapi memperlambat alur presensi cepat di kelas dan menghambat mahasiswa yang tidak memakai sensor biometrik. Kompromi sehat: gunakan Android Keystore AES-GCM standar untuk penyimpanan token + access token berumur pendek (15 menit) dengan refresh token otomatis yang mulus.
- **Keamanan vs Jadwal Pengembangan:** Membangun deteksi anti-tampering native dan pipeline rotasi certificate pinning membutuhkan investasi rekayasa dan koordinasi infrastruktur lintas tim. Dalam batas 1 sprint, investasi paling efektif (*high ROI*) adalah menutup celah berdampak tertinggi terlebih dahulu: **otorisasi server-side (anti-IDOR), penyimpanan token aman, penonaktifan backup/cleartext, dan redaksi log**, sementara kontrol berlapis lanjutan masuk ke backlog rilis berikutnya dengan risiko sisa yang terdokumentasi jelas.
