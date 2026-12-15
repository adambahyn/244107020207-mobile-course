# Minggu 15 - Secure Mobile Development

Project: `campus_notify` (folder `campus_notify/`), versi **1.3.0+4** (`versionName=1.3.0`, `versionCode=4`), package
`com.example.campus_notify`. Perangkat uji: Infinix X6851 `121512545B015596`,
Android 13, 1080×2436.

Dokumen pendukung: [`docs/security-review.md`](docs/security-review.md),
[`docs/threat-model.md`](docs/threat-model.md),
[`docs/risk-register.md`](docs/risk-register.md),
[`docs/run-as-evidence.txt`](docs/run-as-evidence.txt),
[`docs/logcat-evidence.txt`](docs/logcat-evidence.txt),
[`docs/build-release.txt`](docs/build-release.txt),
[`docs/grep-secrets.txt`](docs/grep-secrets.txt),
[`docs/manifest-evidence.txt`](docs/manifest-evidence.txt).

## Ringkasan hasil

| Temuan | Perbaikan | Bukti |
|---|---|---|
| Token sesi di `SharedPreferences` (M9) | `TokenStore` → `FlutterSecureStorage` (AES-GCM, Android Keystore) | `run-as`: **tidak ada** `FlutterSharedPreferences.xml`; `grep -c rahasia123`/`example.ac.id`/`Bearer` → 0; setelah logout `FlutterSecureStorage.xml` = `<map />` |
| `print` payload notifikasi + log di build release (M1, M6) | `safeLog` + `redact()` + gerbang `if (!kDebugMode) return;` | `grep -rn "print(\|debugPrint"` di `lib/` → 0; logcat release → 0 baris log aplikasi |
| TODO signing debug (M8) | `signingConfigs.release` + `key.properties` (di-ignore) | sertifikat rilis SHA-256 `6de1c162…1a9e` cocok dengan keystore |
| Backup/transfer data diizinkan (M1, M2) | `allowBackup="false"` + `dataExtractionRules` + `networkSecurityConfig` (cleartext dimatikan) | `docs/manifest-evidence.txt` |
| Binary tanpa proteksi (M7) | `--obfuscate --split-debug-info=build/symbols` | APK 50.566.131 B (SHA-1 `fd7ba61c…4246e`), AAB 49.628.496 B, 3 berkas `app.android-*.symbols` |
| Kredensial demo tertanam di binary (M1, M9) | F6: field login dikosongkan, `rahasia123` dihapus dari `lib/` | `grep -rn "rahasia123" lib` → 0 hasil |

Mutu kode: `flutter analyze` → `No issues found! (ran in 17.2s)`;
`flutter test` → `00:38 +53: All tests passed!`.

## Perubahan kode

`lib/core/logging.dart`:

```dart
void safeLog(String message, {String name = 'app', Object? error}) {
  if (!kDebugMode) return;                       // release: senyap total
  dev.log(redact(message), name: name, error: error);
}
```

`redact()` menutup `Bearer …`, `token=…`, `api_key=…`, `password=…`, nomor HP,
email. `lib/messaging/push_service.dart` kini hanya mencatat id pesan push,
bukan isi payload.

`lib/features/auth/data/datasources/token_store.dart`: penyimpanan token
pindah ke `FlutterSecureStorage`; `lib/features/auth/data/datasources/api_client.dart`
membaca base URL dari `--dart-define=API_BASE_URL` (default dummy), sehingga
tidak ada endpoint internal yang dikunci di dalam binary.

`android/app/build.gradle.kts`: signing rilis dipakai bila `android/key.properties`
ada, selain itu jatuh ke debug key. Keystore berada di luar repo
(`C:/Users/adamb/keys/`), `key.properties` di-ignore
(`android/.gitignore:12`, diverifikasi `git check-ignore -v`).

## Threat model (ringkas)

Aset: A1 token sesi, A2 API key layanan AI, A3 identitas pengguna (email),
A4 riwayat/b-cache pengumuman, A5 keystore rilis, A6 token push/FCM.
Penthreat:.use-after-login (C1), penyadapan jaringan (C2), akses device lain
(C3), kebocoran log (C4), pembalikan perintah (C5), penyalahgunaan peran (C6).
Seluruh pemetaan OWASP Mobile Top 10 2024 ada di
[`docs/threat-model.md`](docs/threat-model.md).

Risk register berisi 12 risiko (R1–R12): 4 ditutup (token plaintext,
log bocor, backup diizinkan, signing debug), 4 diterima secara sadar
(root/emulator detection, mock auth, data minimization terbatas, LLM prompt
injection), 2 ditunda (certificate pinning — belum ada CA produksi, dan
kecepatan rilis), 2 diterima.

## Screenshot (dari perangkat fisik)

| Berkas | Isi |
|---|---|
| `screenshots/15-01-login.png` | halaman login (build debug) |
| `screenshots/15-02-login-terisi.png` | kredensial uji terisi (kata sandi tertutup titik) |
| `screenshots/15-03-feed-setelah-login.png` | feed pengumuman setelah login |
| `screenshots/15-04-detail-pengumuman.png` | detail pengumuman (`Pengumuman #1003`) |
| `screenshots/15-05-release-obfuscated.png` | build release ter-obfuscate 1.3.0 yang berjalan di perangkat (login + feed dari APK rilis, bukan debug) |

## Cara menjalankan & memverifikasi

```bash
cd campus_notify
flutter analyze && flutter test
flutter build apk --release --obfuscate --split-debug-info=build/symbols
adb install -r build/app/outputs/flutter-apk/app-release.apk

# bukti penyimpanan aman (butuh build DEBUG; pada build rilis run-as ditolak:
#   "run-as: package not debuggable" — lihat docs/run-as-evidence.txt)
flutter build apk --debug && adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb shell run-as com.example.campus_notify ls /data/data/com.example.campus_notify/shared_prefs
adb exec-out "run-as com.example.campus_notify tar -c shared_prefs" > prefs.tar

# bukti log release senyap
adb logcat -c && adb shell monkey -p com.example.campus_notify -c android.intent.category.LAUNCHER 1
adb logcat -d -s flutter:V
```

## Batasan yang disadari

1. Uji token ditolak setelah logout, IDOR, dan interception mitmproxy
   **tidak** dijalankan: backend masih mock in-app
   (`auth_repository_impl.dart` menerbitkan `mock-access-for-$email`).
2. Jalur log 401 (refresh ditolak) tidak bisa dipancing di perangkat; yang
   diuji adalah guard `kDebugMode` + unit test redaksi.
3. Pindaian MobSF tidak dijalankan (tidak ada Docker/MobSF di mesin ini);
   perintahnya tercatat di `docs/security-review.md` §6.
4. Bukti `run-as` diambil pada build **debug**; pada build release `run-as`
   ditolak oleh Android (app tidak `debuggable`).
5. Certificate pinning ditunda sampai CA/endpoint produksi tersedia (R3).
