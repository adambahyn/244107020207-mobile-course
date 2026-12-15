# Laporan Pengujian — `campus_notify` (Minggu 12)

## 1. Lingkup dan strategi

Piramida pengujian yang dipakai:

| Lapis | Alat | Jumlah | Kecepatan | Butuh perangkat |
|---|---|---:|---|---|
| Unit test | `flutter test` | 34 | < 2 s | tidak |
| Widget test | `flutter test` | 15 | < 5 s | tidak |
| Integration test | `flutter test integration_test/app_test.dart` | 1 skenario | ~2 menit | ya |
| Screenshot | `flutter drive` + `takeScreenshot` | 4 gambar | ~2 menit | ya |

Target pengujian dipilih dari risiko, bukan dari yang mudah diuji:

1. **Auth** (belum ada test sama sekali di Minggu 11) — validasi kredensial,
   penyimpanan token, refresh, logout. Ini jalur yang menyangkut sesi pengguna.
2. **Pencarian pengumuman** — sudah ada unit test dari minggu sebelumnya,
   ditambah widget test halaman dan integration test alur nyata.
3. **Alur utama end-to-end** — login → feed → cari → detail → logout.

## 2. Perubahan kode yang memungkinkan pengujian

`AuthRepositoryImpl` bergantung pada `TokenStore` yang menyentuh
`FlutterSecureStorage` (platform channel Keystore). Di `flutter test` channel itu
tidak ada, sehingga:

- `TokenStore` diubah menjadi `abstract interface class`;
- implementasi lama dipindah ke `SecureTokenStore implements TokenStore`;
- `tokenStoreProvider` menjadi `Provider<TokenStore>` yang mengembalikan
  `SecureTokenStore()`;
- test menyuntikkan `test/fakes/fake_token_store.dart` (map in-memory).

Tidak ada logika produksi yang dihapus atau dilemahkan; perilaku aplikasi tetap
sama (dibuktikan integration test di perangkat).

## 3. Skenario dan hasil

### 3.1 Unit test auth (`test/auth_repository_test.dart`)

| # | Skenario | Input | Harapan | Hasil |
|---|---|---|---|---|
| 1 | Login valid | `adam@student.polinema.ac.id` / `rahasia123` | access + refresh tersimpan di store | lulus |
| 2 | Email tanpa `@` | `adam.student.polinema.ac.id` | `Failure` validasi, store tetap kosong | lulus |
| 3 | Password 5 karakter | `12345` | ditolak (batas 6) | lulus |
| 4 | Refresh tanpa token | refresh kosong | gagal, tidak menulis access | lulus |
| 5 | Refresh valid | refresh tersimpan | access baru dikembalikan | lulus |
| 6 | Logout | sesi aktif | access dan refresh terhapus | lulus |

### 3.2 Widget test login (`test/login_page_test.dart`)

| # | Skenario | Harapan | Hasil |
|---|---|---|---|
| 1 | Halaman awal | dua field tampil, belum ada pesan error | lulus |
| 2 | Submit password pendek | pesan error validasi tampil | lulus |
| 3 | Submit kredensial valid | sesi tersimpan, tidak ada pesan error | lulus |

### 3.3 Integration test (`integration_test/app_test.dart`)

Perangkat: Infinix X6851 (Android 13, 1080×2436), device id `121512545B015596`,
APK debug, package `com.example.campus_notify`.

| Langkah | Aksi | Harapan | Hasil |
|---|---|---|---|
| 1 | Buka app | halaman login atau beranda (jika sesi tersimpan) | lulus |
| 2 | Tap `login-button` (setelah aktif) | masuk beranda | lulus |
| 3 | Cek `home-list` | daftar pengumuman tampil | lulus |
| 4 | Cek `tile-3` | item data lokal ada | lulus |
| 5 | Buka pencarian, ketik "beasiswa" | hasil muncul | lulus |
| 6 | Tap `logout-button` | kembali ke `login-button` | lulus |

Catatan teknis dari kegagalan pertama (didokumentasikan karena mengubah desain test):

- Run pertama gagal di `expect(find.byKey(Key('home-list')))` karena
  `pumpAndSettle()` selesai sebelum state feed siap → diganti polling `_waitFor`
  (200 ms, maks 20–30 detik).
- Run kedua gagal karena tap dilakukan saat tombol login masih nonaktif
  (`authStateProvider` berstatus loading membaca token) → ditambah
  `_tapLoginWhenEnabled` yang menunggu `FilledButton.onPressed != null`.

## 4. Coverage

`flutter test --coverage` → **389/526 baris = 74,0%**.

| Area | Coverage | Catatan |
|---|---:|---|
| `features/auth/data/repositories` | 100% | inti validasi + token |
| `features/auth/presentation/pages` | 100% | widget test |
| `features/announcements/data/datasources` | 100% | data lokal |
| `features/announcements/presentation/pages` | 95,5% | |
| `features/ai/data/repositories` | 96,7% | |
| `features/auth/data/datasources` | 0% | `SecureTokenStore` + `ApiClient` butuh platform channel/HTTP |
| `features/announcements/presentation/providers` | 31,5% | paginasi baru teruji lewat widget test |

Angka 74,0% bukan target; yang penting jalur berisiko (validasi login, simpan/hapus
token, render halaman) tercakup. Tiga file 0% dicatat sebagai celah, bukan disembunyikan.

## 5. Reproduksi

```bash
cd campus_notify
flutter analyze
flutter test --coverage
flutter test integration_test/app_test.dart -d 121512545B015596
flutter drive --driver=test_driver/integration_test.dart \
  --target=integration_test/screenshot_test.dart -d 121512545B015596
```

## 6. Keterbatasan

- `SecureTokenStore`, `ApiClient` (retry 401), dan `AiKeyStore` belum diuji otomatis.
- Integration test bergantung pada data lokal dan latensi sumber data; angka waktu
  bukan benchmark.
- Tidak ada CI yang menjalankan integration test (butuh emulator/perangkat).
