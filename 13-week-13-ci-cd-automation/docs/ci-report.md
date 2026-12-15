# Laporan CI/CD — Minggu 13

## Status akhir

| Item | Status | Bukti |
|---|---|---|
| Berkas pipeline `flutter-ci.yml` | selesai | `workflows/flutter-ci.yml` (deliverable jobsheet) dan `.github/workflows/flutter-ci.yml` (siap dijalankan) |
| Verifikasi pipeline secara lokal | lulus | `flutter analyze`, `flutter test`, `dart format --set-exit-if-changed` |
| Run GitHub Actions | **belum berhasil dijalankan** | push `.github/workflows/**` ditolak GitHub — lihat §Pencatatan hambatan |

## Verifikasi lokal (perintah yang sama dengan pipeline)

```
$ flutter pub get
... Got dependencies! (105 packages)

$ dart format --output=none --set-exit-if-changed lib test integration_test
(tanpa output = semua file sudah sesuai format)

$ flutter analyze --fatal-infos
No issues found! (ran in 16.6s)

$ flutter test --coverage
00:49 +49: All tests passed!

$ git rev-parse --short HEAD
6105594
```

## Pencatatan hambatan: kenapa Actions belum jalan

Commit `6105594` ( Minggu 13 ) sudah masuk `develop`, tetapi berkas
`.github/workflows/flutter-ci.yml` harus dipisah karena push ditolak GitHub:

```
remote: error: refusing to allow an OAuth App to create or update workflow
remote: `.github/workflows/flutter-ci.yml` without `workflow` scope
! [remote rejected]     develop -> develop
```

Token `gh` yang tersimpan di keyring dibuat lewat device flow dengan scope
`gist, read:org, repo` — tidak punya `workflow`, sehingga setiap commit yang
menambah/mengubah berkas di `.github/workflows/` ditolak:

```
$ gh auth status
  - Token scopes: 'gist', 'read:org', 'repo'
```

Perbaikan (butuh persetujuan di browser, tidak bisa dilakukan agen):

```
$ gh auth refresh -h github.com -s workflow      # masukkan one-time code di github.com/login/device
$ git add .github/workflows/flutter-ci.yml
$ git commit -m "week13: aktifkan pipeline Flutter CI di GitHub Actions"
$ git push origin develop                        # push ini memicu run "Flutter CI"
```

Setelah run selesai, bagian di bawah ini diisi dengan tautan run, durasi tiap
job, dan daftar artifact.

## Konfigurasi pipeline

Trigger: `push` dan `pull_request` ke `develop`/`main` dengan filter path
(project Minggu 13 + berkas workflow), plus `workflow_dispatch` untuk jalankan
manual.

Proteksi: `permissions: contents: read` (token CI tidak bisa menulis repo),
`concurrency` dengan `cancel-in-progress: true` (commit baru membatalkan run
lama), kredensial signing hanya lewat `secrets.*`, dan step penghapusan
`keystore.jks`/`key.properties` dengan `if: always()` supaya runner tidak
menyimpan kredensial setelah build.

Tahap: checkout → Java 17 (Temurin) → Flutter stable (bercache) → `pub get` →
format → analyze → test + coverage → signing opsional → build APK → build AAB →
hapus kredensial → unggah artifact `android-builds` (APK + AAB) dan `coverage`
(lcov.info).

## Perbedaan build lokal vs pipeline

`build.gradle.kts` project ini sudah memakai signing kondisional:

```kotlin
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseKey = keystorePropertiesFile.exists()
...
signingConfig = if (hasReleaseKey) signingConfigs.getByName("release")
                else signingConfigs.getByName("debug")
```

- Lokal (Minggu 15): `android/key.properties` ada dan menunjuk keystore di luar
  repo → AAB ditandatangani kunci rilis.
- CI tanpa secret: `hasReleaseKey == false` → AAB debug-key, artifact dianggap
  build verifikasi, bukan rilis.
- CI dengan secret (`KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`): file
  dibuat pada langkah signing lalu dihapus. Nilai secret tidak pernah ditulis di
  YAML maupun di-log.

## Integrasi test dan pipeline

Pipeline hanya menjalankan `flutter test` (unit + widget, 49 test) karena
`ubuntu-latest` tidak punya perangkat Android fisik. Integration test
(`integration_test/app_test.dart`, `integration_test/screenshot_test.dart`)
tetap dijalankan di perangkat `121512545B015596` lewat `flutter test -d` dan
`flutter drive` (bukti: `../12-week-12-testing-quality-assurance/screenshots/`).

## Keterbatasan

- Bukti run Actions belum ada pada laporan ini karena hambatan scope token di
  atas; tidak ada klaim run palsu.
- Versi Flutter/Gradle di runner Ubuntu bisa berbeda dari mesin Windows lokal,
  sehingga waktu build tidak identik.
