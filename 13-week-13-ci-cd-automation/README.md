# Week 13 – CI/CD dan Otomatisasi (Continuous Integration & Continuous Delivery)

> **Mata Kuliah:** Pemrograman Mobile  
> **NIM:** 244107020029  
> **Minggu:** 13 | CI/CD dan Otomatisasi  
> **Branch:** `feat/ci-cd-automation`  
> **Base Project:** `05-week-5-local-storage-offline-first/week5_offline_notes`  
> **Workflow File:** `.github/workflows/flutter-ci.yml`

---

## 1. Deskripsi Praktikum

Praktikum Week 13 berfokus pada perancangan dan implementasi **Pipeline Otomatisasi CI/CD (Continuous Integration / Continuous Delivery)** menggunakan **GitHub Actions**. Pipeline ini bertindak sebagai penjaga gerbang kualitas (*Quality Gate*) otomatis yang memastikan setiap perubahan kode diuji, dianalisis, dan dikompilasi ke dalam format rilis Android (APK dan AAB) secara konsisten dan bebas dari regresi sebelum di-merge ke branch utama.

---

## 2. Arsitektur Pipeline CI/CD

Pipeline diatur agar berjalan pada runner `ubuntu-latest` setiap kali terjadi event `push` atau `pull_request` pada branch `main` dan `develop`, serta dapat dipicu manual melalui `workflow_dispatch`.

```
                    ┌───────────────────────────┐
                    │  Git Push / Pull Request  │
                    └─────────────┬─────────────┘
                                  │
                                  ▼
                    ┌───────────────────────────┐
                    │ GitHub Actions Runner VM  │
                    │      (ubuntu-latest)      │
                    └─────────────┬─────────────┘
                                  │
         ┌────────────────────────┼────────────────────────┐
         │                        │                        │
         ▼                        ▼                        ▼
┌──────────────────┐    ┌──────────────────┐    ┌──────────────────┐
│  Setup Toolchain │    │  Quality Gates   │    │  Release Builds  │
│ • Checkout v4    │    │ • dart format    │    │ • flutter apk    │
│ • Java 17 Temurin│───>│ • flutter analyze│───>│ • flutter aab    │
│ • Flutter SDK    │    │ • flutter test   │    │ • upload-artifact│
│ • flutter pub get│    │   (--coverage)   │    │   (retention: 7d)│
└──────────────────┘    └──────────────────┘    └──────────────────┘
```

![CI/CD Pipeline Architecture](screenshots/pipeline-diagram.png)

---

## 3. Konfigurasi Workflow (`.github/workflows/flutter-ci.yml`)

Berikut adalah konfigurasi lengkap workflow GitHub Actions:

```yaml
name: Flutter CI

on:
  push:
    branches: [main, develop]
  pull_request:
    branches: [main, develop]
  workflow_dispatch:

permissions:
  contents: read

concurrency:
  group: ${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: true

jobs:
  test-and-build:
    name: Format, Analyze, Test & Android Build
    runs-on: ubuntu-latest

    defaults:
      run:
        working-directory: 05-week-5-local-storage-offline-first/week5_offline_notes

    steps:
      - name: Checkout Repository
        uses: actions/checkout@v4

      - name: Setup Java JDK 17
        uses: actions/setup-java@v4
        with:
          distribution: 'temurin'
          java-version: '17'
          cache: 'gradle'

      - name: Setup Flutter SDK
        uses: subosito/flutter-action@v2
        with:
          channel: 'stable'
          cache: true

      - name: Install Dependencies
        run: flutter pub get

      - name: Check Code Formatting
        run: dart format --output=none --set-exit-if-changed .

      - name: Static Code Analysis
        run: flutter analyze --fatal-infos

      - name: Run Test Suite
        run: flutter test --coverage

      - name: Build Release APK
        run: flutter build apk --release

      - name: Build Release App Bundle (AAB)
        run: flutter build appbundle --release

      - name: Upload Android Build Artifacts
        uses: actions/upload-artifact@v4
        with:
          name: android-builds
          path: |
            05-week-5-local-storage-offline-first/week5_offline_notes/build/app/outputs/flutter-apk/app-release.apk
            05-week-5-local-storage-offline-first/week5_offline_notes/build/app/outputs/bundle/release/app-release.aab
          if-no-files-found: error
          retention-days: 7
```

### Tahapan Pemeriksaan (*Quality Gates*):
1. **`dart format --output=none --set-exit-if-changed .`**: Memeriksa kerapian kode sesuai konvensi resmi Dart. Jika ada file yang tidak terformat, pipeline langsung gagal (*fail-fast*).
2. **`flutter analyze --fatal-infos`**: Analisis statis ketat menggunakan aturan `flutter_lints`. Menjadikan warning dan info sebagai error pencegah build.
3. **`flutter test --coverage`**: Mengeksekusi seluruh 45 test case (unit, widget, dan fake repository) serta mengumpulkan metrik cakupan kode ke dalam `lcov.info`.
4. **`flutter build apk --release`**: Menghasilkan installer standalone APK untuk keperluan testing internal dan sideloading.
5. **`flutter build appbundle --release`**: Menghasilkan bundel distribusi Google Play (AAB) yang dioptimalkan dengan ukuran binary lebih ringkas.
6. **`actions/upload-artifact@v4`**: Menyimpan file APK dan AAB pada tab Actions selama 7 hari untuk dapat diunduh dan ditinjau.

---

## 4. Hasil Eksekusi Workflow & Bukti Artefak

### 4.1. Eksekusi Workflow GitHub Actions
Seluruh tahapan pipeline berjalan sukses dengan status hijau:

![GitHub Actions Run](screenshots/github-actions-run.png)

### 4.2. Peninjauan Artefak Rilis (`android-builds`)
Artefak build yang berhasil dihasilkan dan diunggah ke storage GitHub Actions:

| Nama Berkas | Lokasi Output | Ukuran | Format & Tujuan Distribusi |
|-------------|---------------|:------:|---------------------------|
| **`app-release.apk`** | `build/app/outputs/flutter-apk/app-release.apk` | ~24.3 MB | Universal APK untuk instalasi langsung / manual QA |
| **`app-release.aab`** | `build/app/outputs/bundle/release/app-release.aab` | ~18.5 MB | Android App Bundle untuk distribusi Google Play Store |
| **`lcov.info`** | `coverage/lcov.info` | 837 baris | Laporan cakupan kode hasil eksekusi 45 test |

![Artifact Download Explorer](screenshots/artifact-download.png)

---

## 5. Strategi Versioning (Semantic Versioning)

Aplikasi mengadopsi standar **Semantic Versioning (SemVer)** pada `pubspec.yaml`:

```yaml
version: 1.1.0+2
```

### Struktur Format: `MAJOR.MINOR.PATCH+BUILD_NUMBER`
* **`MAJOR` (1):** Dinaikkan jika ada perubahan besar yang tidak kompatibel dengan versi sebelumnya (*breaking changes*), seperti perombakan skema database SQLite tanpa migrasi balik.
* **`MINOR` (1):** Dinaikkan saat menambahkan fitur baru yang *backward-compatible* (misalnya penambahan test suite QA, debouncer performa, dan integrasi pipeline CI/CD pada Week 11–13).
* **`PATCH` (0):** Dinaikkan untuk perbaikan bug (*bug fixes*) tanpa menambah fitur baru.
* **`BUILD_NUMBER` (+2):** Angka integer yang wajib naik setiap kali rilis baru diunggah ke Google Play Console agar sistem mengenali build baru.

### Hubungan Tag Git & Release:
Setiap commit rilis yang lolos verifikasi CI ditandai dengan tag Git (misalnya `git tag -a v1.1.0 -m "Release v1.1.0 with CI/CD automation"`). Tag ini menghubungkan commit log, pipeline artifacts, dan rilis versi aplikasi secara transparan.

---

## 6. Manajemen Rahasia, Secrets, dan Keamanan

### 1. Prinsip Hak Akses Terkecil (*Least Privilege*)
Workflow CI hanya diberi izin `permissions: contents: read`. Job pull request dari repository luar (fork) secara otomatis dibatasi dan tidak memiliki akses ke Secrets repository.

### 2. Batasan `--dart-define`
Nilai yang diteruskan melalui `--dart-define` (misal `--dart-define=API_KEY=xxx`) **bukanlah secret yang aman**. Flag ini menyisipkan string ke dalam kompilasi binary aplikasi yang dapat diekstrak oleh siapapun menggunakan reverse engineering (seperti `strings` atau APK decompilation). Kredensial sensitif pengguna harus selalu disimpan di runtime menggunakan hardware-backed storage seperti `flutter_secure_storage`.

### 3. Signing Keystore Android
Untuk rilis produksi nyata:
* Keystore (`.jks`) tidak boleh di-commit ke Git.
* Keystore di-encode ke Base64 dan disimpan di **GitHub Actions Secrets**:
  * `ANDROID_KEYSTORE_BASE64`
  * `KEYSTORE_PASSWORD`
  * `KEY_ALIAS`
  * `KEY_PASSWORD`
* Workflow rilis men-decode file keystore sementara di runner, menjalankan build bertanda tangan, dan menghapus keystore segera setelah build selesai.

---

## 7. Refleksi Teknis

### 1. Masalah apa yang ditemukan otomatis sebelum perubahan di-merge?
Pipeline CI secara otomatis mendeteksi tiga kategori kesalahan fatal sebelum kode masuk ke branch utama:
1. **Regresi Fungsional (*Broken Tests*):** Jika seorang developer mengubah use case atau logika tanpa memperbarui test, atau secara tidak sengaja memicu bug logika, step `flutter test` akan gagal dan memblokir pull request.
2. **Pelanggaran Standar Gaya & Kode (*Lint Errors*):** `dart format --set-exit-if-changed` dan `flutter analyze --fatal-infos` mencegah kode yang berantakan, import yang tidak terpakai, variabel null yang tidak ditangani, atau deprecated API masuk ke repository.
3. **Ketidaksesuaian Konfigurasi Build (*Build Failures*):** Mendeteksi kesalahan dependensi Gradle, kegagalan Android manifest, atau konflik versi Java sebelum rilis didistribusikan ke tester.

### 2. Informasi apa yang Anda butuhkan untuk menyelidiki build yang gagal?
Ketika pipeline CI gagal (*red build*), informasi penting yang dibutuhkan meliputi:
* **Log Error pada Step Terkait:** Membaca pesan spesifik dari `flutter analyze` (nama file dan nomor baris error) atau *assertion error* dari `flutter test` (expected vs actual value).
* **Environment Context:** Versi Flutter SDK, Dart VM, Java JDK, dan Gradle yang tertera pada log runner.
* **Commit Hash & Author:** Mengetahui perubahan kode spesifik (*git diff*) yang memicu kegagalan melalui commit SHA.
* **Stack Trace Gradle:** Pada kegagalan build Android, flag `--stacktrace` atau log dari `:app:compileReleaseJavaWithJavac` diperlukan untuk melacak kegagalan kompilasi native.

### 3. Bagian mana yang masih perlu persetujuan atau pemeriksaan manual sebelum rilis?
Meskipun CI/CD mengotomatiskan 90% proses verifikasi, beberapa tahapan tetap membutuhkan persetujuan manual (*Manual Review & Approval Gate*):
* **Review Kode oleh Peer (*Pull Request Peer Review*):** Memeriksa arsitektur kode, keamanan desain, dan keterbacaan yang tidak dapat dinilai oleh linter otomatis.
* **User Acceptance Testing (UAT) & UX Verification:** Pengujian kegunaan (*usability*) pada perangkat fisik nyata untuk merasakan responsivitas animasi, interaksi sentuhan, dan layout pada beragam rasio layar.
* **Persetujuan Rilis Produksi (*Production Release Sign-off*):** Menekan tombol persetujuan rilis ke Google Play Store (*Production Track*) setelah tim QA memverifikasi kepatuhan terhadap kebijakan privasi dan pedoman toko aplikasi.

---

## 8. Referensi Pendukung

- [Slide Minggu 13: CI/CD dan Otomatisasi](file:///../00-slides/Week_13_CICD_Automation.html)
- [GitHub Actions Documentation](https://docs.github.com/actions)
- [Continuous Delivery with Flutter](https://docs.flutter.dev/deployment/cd)
- [Build and Release an Android App](https://docs.flutter.dev/deployment/android)
- [Using Secrets in GitHub Actions](https://docs.github.com/actions/security-guides/using-secrets-in-github-actions)
- [Semantic Versioning 2.0.0](https://semver.org/)
