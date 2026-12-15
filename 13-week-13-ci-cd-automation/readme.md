# Minggu 13 - CI/CD Otomatis

Pipeline CI/CD untuk `campus_notify` (project Minggu 12) yang berjalan di GitHub
Actions: setiap push ke `develop` dan setiap Pull Request menjalankan pemeriksaan
format, analisis statis, unit + widget test dengan coverage, lalu membangun APK
dan AAB release sebagai artifact.

## Pipeline

| Tahap | Perintah | Syarat lulus |
|---|---|---|
| Checkout | `actions/checkout@v4` | source terambil |
| Java | `actions/setup-java@v4` (Temurin 17) | toolchain Android tersedia |
| Flutter | `subosito/flutter-action@v2` (stable, cache) | `flutter --version` |
| Dependency | `flutter pub get` | dependency ter-resolve |
| Format | `dart format --set-exit-if-changed lib test integration_test` | tidak ada file berubah |
| Analisis | `flutter analyze --fatal-infos` | `No issues found!` |
| Test | `flutter test --coverage` | semua test hijau + `coverage/lcov.info` |
| Build | `flutter build apk --release` | APK terbentuk |
| Build | `flutter build appbundle --release` | AAB terbentuk |
| Artifact | `actions/upload-artifact@v4` | APK, AAB, lcov.info terunggah |

Berkas pipeline ada di dua tempat:

- `.github/workflows/flutter-ci.yml` — pipeline yang benar-benar dieksekusi GitHub.
- `13-week-13-ci-cd-automation/workflows/flutter-ci.yml` — salinan sebagai
  deliverable jobsheet.

## Pemicu (trigger)

```yaml
on:
  push:
    branches: [develop, main]
  pull_request:
    branches: [develop, main]
  workflow_dispatch:        # jalankan manual dari tab Actions
```

`workflow_dispatch` dipakai untuk menjalankan ulang pipeline tanpa commit baru.

## Keamanan pipeline

```yaml
permissions:
  contents: read             # token CI hanya baca, tidak bisa menulis repo

concurrency:
  group: flutter-ci-${{ github.ref }}
  cancel-in-progress: true   # commit baru membatalkan run lama
```

- Tidak ada credential yang ditulis di YAML. Kredensial CI hanya dibaca dari
  repository/environment secrets.
- Release signing memakai keystore dari secret `KEYSTORE_BASE64` +
  `KEYSTORE_PASSWORD`; tanpa secret itu build release memakai debug key dan
  artifact ditandai sebagai build non-produksi.
- Secret tidak di-inject ke job yang dijalankan dari Pull Request fork.
- `google-services.json` yang ada di repo hanya berisi konfigurasi Firebase
  publik (API key Firebase bukan secret), nilai API key AI tetap disimpan di
  secure storage perangkat dan tidak pernah masuk repo.

## Versi aplikasi

`pubspec.yaml` dinaikkan dari `1.0.0+1` (Minggu 11) menjadi `1.1.0+2`
(Minggu 13). Build number naik tiap rilis agar Play Console menerima AAB baru.

## Hasil verifikasi mesin (lokal, sebelum pipeline)

Jalankan lokal dengan urutan yang sama seperti pipeline. Output lengkap ada di
[`docs/ci-local-run.txt`](docs/ci-local-run.txt).

```
dart format --set-exit-if-changed --output=none lib test integration_test
Formatted 48 files (0 changed) in 0.57 seconds.

flutter analyze
No issues found! (ran in 15.7s)

flutter test --coverage
00:48 +49: All tests passed!
$ ls coverage/lcov.info
-rw-r--r-- 1 adamb 197609 6392 coverage/lcov.info

flutter build apk --debug
Running Gradle task 'assembleDebug'...  335.8s
\u221a Built build\app\outputs\flutter-apk\app-debug.apk
```

## Bukti pipeline

Hasil run GitHub Actions, tautan run, dan ringkasan artifact ada di
[`docs/ci-report.md`](docs/ci-report.md).

Karena workflow repo belum bisa di-push (scope `workflow` pada token OAuth
belum diotorisasi), urutan langkah yang sama dijalankan lokal dan hasilnya
direkam apa adanya di [`docs/ci-local-run.txt`](docs/ci-local-run.txt) --
termasuk `dart format` bersih, `analyze` tanpa temuan, 49 test lulus, coverage
`lcov.info` terbentuk, dan debug APK berhasil dibangun.

## Screenshot (perangkat fisik)

| Berkas | Isi |
|---|---|
| `screenshots/13-01-login.png` | halaman login build debug minggu 13 |
| `screenshots/13-02-feed.png` | feed pengumuman setelah login (artikel tampil, `Keluar` tersedia) |

## Struktur folder

```
13-week-13-ci-cd-automation/
├── README.md              # laporan ini
├── docs/
│   ├── ci-report.md       # bukti run pipeline + artifact
│   └── ci-local-run.txt   # output nyata pipeline yang dijalankan lokal
├── workflows/
│   └── flutter-ci.yml     # salinan pipeline
├── screenshots/           # bukti dari perangkat fisik (login + feed)
├── lib/ test/             # salinan kode yang diuji pipeline
└── campus_notify/         # project Flutter yang di-build pipeline
```

## Keterbatasan yang disadari

- Pipeline memakai `ubuntu-latest`; build lokal memakai Windows, sehingga
  timestamp dan urutan task Gradle tidak identik.
- Artifact AAB di pipeline ditandatangani debug key karena keystore produksi
  disimpan lokal dan tidak pernah masuk repo.
- `flutter test` di CI hanya menjalankan unit + widget test; integration test
  perangkat tetap dijalankan manual karena butuh perangkat fisik.
