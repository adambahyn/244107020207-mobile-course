# Minggu 12 - Pengujian dan Jaminan Kualitas

Pengujian `campus_notify` (project Minggu 11): refaktor kecil agar auth bisa
diuji tanpa perangkat, lalu tulis unit test, widget test, integration test,
dan ukur coverage.

## Ringkasan hasil

| Pemeriksaan | Hasil |
|---|---|
| `flutter analyze` | No issues found |
| `flutter test` | **49 test lulus** (9 di antaranya test auth baru) |
| `flutter test --coverage` | **74,0%** line coverage (389/526 baris) |
| Integration test di perangkat | **lulus** — Infinix X6851 (Android 13), 1 skenario, 4 assertion |
| `dart format --set-exit-if-changed` | bersih |

Rincian coverage per file: [`docs/coverage-summary.txt`](docs/coverage-summary.txt) ·
data mentah lcov: [`coverage/lcov.info`](coverage/lcov.info) ·
laporan lengkap: [`docs/test-report.md`](docs/test-report.md).

## Perubahan kode (agar bisa diuji)

| File | Perubahan |
|---|---|
| `lib/features/auth/data/datasources/token_store.dart` | `TokenStore` jadi `abstract interface class`; implementasi Keystore dipisah ke `SecureTokenStore implements TokenStore` |
| `lib/features/auth/presentation/providers/auth_providers.dart` | `tokenStoreProvider` bertipe `Provider<TokenStore>` dan membuat `SecureTokenStore()` |
| `lib/main.dart` | `PerfOverlay` + `lib/core/perf` dibuang (instrumen Minggu 11 bukan bagian deliverable Minggu 12) |
| `pubspec.yaml` | tambah dev dependency `integration_test` (SDK Flutter) |

Alasan refaktor: `FlutterSecureStorage` memanggil platform channel Keystore yang
tidak ada di `flutter test`, sehingga tanpa abstraksi `AuthRepositoryImpl` tidak
bisa diuji. Dengan `TokenStore` sebagai interface, test menyuntikkan
`test/fakes/fake_token_store.dart` (in-memory) — tanpa mock framework tambahan.

## Test yang ditulis

**Unit test — `test/auth_repository_test.dart` (6 test)**

- kredensial valid menyimpan token ke store
- email tanpa `@` ditolak dan tidak menulis token
- kata sandi 5 karakter ditolak (batas bawah 6)
- refresh token kosong gagal
- refresh token valid mengembalikan access baru
- logout menghapus access dan refresh

**Widget test — `test/login_page_test.dart` (3 test)**

- tampilan awal: field kosong, belum ada pesan error
- kata sandi pendek menampilkan pesan error validasi
- kredensial valid menyimpan sesi tanpa pesan error

**Integration test — `integration_test/app_test.dart` (1 skenario, perangkat fisik)**

login → daftar pengumuman tampil (`tile-3` ada di data lokal) → buka pencarian →
cari "beasiswa" → hasil muncul → kembali → logout → kembali ke halaman login.
Test memakai polling `_waitFor` (200 ms, maks 20–30 detik) karena state feed
bergantung pada latensi sumber data; tombol login ditunggu sampai `onPressed`
non-null (`authStateProvider` masih memuat sesi saat frame pertama).

**Screenshot perangkat — `integration_test/screenshot_test.dart` + `test_driver/integration_test.dart`**

Dijalankan dengan `flutter drive` (bukan `flutter test`) supaya screenshot diambil
dari surface Flutter asli lewat `IntegrationTestWidgetsFlutterBinding.takeScreenshot`.

## Analisis coverage

Cakupan tinggi: `auth/data/repositories` 100%, `auth/presentation/pages` 100%,
`announcements/data/datasources` 100%, `announcements/presentation/pages` 95,5%,
`ai/data/repositories` 96,7%.

Celah yang jujur dicatat:

- `auth/data/datasources/token_store.dart` 0% dan `api_client.dart` 0% — keduanya
  butuh platform channel Keystore / HTTP nyata. Yang diuji adalah kontrak
  `TokenStore` lewat fake; `SecureTokenStore` dan retry 401 Dio belum tersentuh test.
- `announcements/presentation/providers/announcement_providers.dart` 14% —
  paginasi (`readPage`) baru teruji lewat widget test halaman, bukan unit test provider.
- `ai/data/datasources/ai_key_store.dart` 11,1% — sama, butuh Keystore.

Cara menutup: `TestDefaultBinaryMessengerBinding` untuk channel
`plugins.it_nomads.com/flutter_secure_storage`, dan `DioAdapter`/server lokal
untuk `api_client.dart`. Belum dikerjakan karena di luar cakupan jobsheet minggu ini.

## Screenshot

| File | Isi |
|---|---|
| `screenshots/12-01-login.png` | halaman login sebelum submit |
| `screenshots/12-02-home.png` | daftar pengumuman setelah login |
| `screenshots/12-03-search.png` | hasil pencarian "beasiswa" |
| `screenshots/12-04-logout.png` | kembali ke halaman login setelah logout |

## Cara menjalankan

```bash
cd campus_notify
flutter pub get
flutter analyze
flutter test --coverage
# integration test di perangkat (butuh HP tersambung, USB debugging aktif)
flutter test integration_test/app_test.dart -d <device-id>
# screenshot (butuh test_driver)
flutter drive --driver=test_driver/integration_test.dart \
  --target=integration_test/screenshot_test.dart -d <device-id>
```

## Batasan

- Integration test dan screenshot butuh perangkat/emulator; di CI hanya unit +
  widget test yang jalan (lihat Minggu 13).
- `SecureTokenStore`, `ApiClient`, dan `AiKeyStore` belum tercakup test otomatis
  (butuh fake platform channel).
- Angka coverage berasal dari `flutter test --coverage` pada commit ini, bukan
  angka ideal; tidak ada test yang di-skip atau dihapus agar coverage naik.
