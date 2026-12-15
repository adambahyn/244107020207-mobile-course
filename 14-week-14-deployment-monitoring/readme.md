# Minggu 14 - Deployment dan Monitoring

Project: `campus_notify` (folder `campus_notify/`), versi **1.2.0+3**
(`versionName=1.2.0`, `versionCode=3`), package `com.example.campus_notify`.
Perangkat uji: Infinix X6851 `121512545B015596`, Android 13, 1080×2436.

Dokumen pendukung: [`docs/release-report.md`](docs/release-report.md),
[`docs/monitoring-evidence.txt`](docs/monitoring-evidence.txt),
[`docs/signature-evidence.txt`](docs/signature-evidence.txt).

## Ringkasan hasil

| Yang dikerjakan | Bukti nyata |
|---|---|
| Build rilis APK + AAB | APK 54.472.169 B (12:55), AAB 54.248.412 B / `bundleRelease` 284,4 s (13:00) |
| Signing rilis (bukan debug key) | sertifikat `CN=Adam Bahy Maulana, OU=JTI Polinema, O=Polinema, L=Malang, C=ID`, SHA-256 `6de1c162…1a9e`, sama dengan keystore |
| Rilis dipasang & dijalankan di perangkat | `adb install -r app-release.apk` → `Success`, `versionName=1.2.0`, login → feed tampil |
| Crash reporting | Crashlytics 20.1.1 terinisialisasi; crash uji (`adb shell am crash`) tercatat lalu **terunggah** (`Status Code: 200` ke `crashlyticsreports-pa.googleapis.com`) |
| Analytics | `FirebaseInitProvider: FirebaseApp initialization successful`; event `login_success` dengan parameter `method` saja (tanpa data pribadi) |
| Log rilis | `adb logcat -d -s flutter:V` → 0 baris log aplikasi (hanya baris engine) |
| Mutu | `flutter analyze` → `No issues found! (ran in 110.2s)`; `flutter test` → `00:53 +49: All tests passed!` |

## Perubahan kode

`lib/core/monitoring.dart` (baru):

```dart
class Monitoring {
  static void install() {                       // pasang penangkap error global
    final prior = FlutterError.onError;
    FlutterError.onError = (details) {
      prior?.call(details);
      crashlytics.recordFlutterFatalError(details);
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      crashlytics.recordError(error, stack, fatal: false);
      return true;
    };
  }

  static Future<void> logEvent(String name, [Map<String, Object> params = const {}]) async { ... }
  static Future<void> logError(Object error, StackTrace stack, {required String context}) async { ... }
}
```

- `lib/main.dart:14` → `Monitoring.install()`.
- `lib/features/auth/presentation/pages/login_page.dart:37` →
  `await Monitoring.logEvent('login_success', {'method': 'email'});`
- `android/app/build.gradle.kts` → blok signing rilis (`key.properties` +
  `signingConfigs.release`), key di luar repo, `key.properties` di-ignore.
- `pubspec.yaml` → `firebase_crashlytics ^5.4.1`, `firebase_analytics ^12.6.1`.

Aturan main yang dijaga di `Monitoring`: **tidak pernah** mengirim NIM, email,
nomor HP, isi pengumuman, atau token ke Analytics; kegagalan Analytics tidak
menjatuhkan aplikasi (ditangani di `catch`).

## Distribusi

Yang benar-benar dijalankan: sideload APK rilis ke perangkat uji lewat
`adb install -r` (bukti `versionName=1.2.0` + login berhasil).

Yang **tidak** bisa dijalankan di lingkungan ini, beserta alasannya:

| Jalur | Alasan |
|---|---|
| Play Console Internal Testing | tidak ada akun/service account Play, upload AAB wajib dilakukan pemilik akun |
| Firebase App Distribution | CLI `firebase` tidak terpasang dan proyek tidak dapat diakses |
| `flutter build ipa` | butuh macOS + Xcode + sertifikat Apple |

Perintah yang sudah disiapkan untuk jalur Play/FAD ada di
[`docs/release-report.md`](docs/release-report.md) §3.2 — belum dieksekusi, jadi
tidak diklaim sebagai hasil.

## Screenshot

| Berkas | Isi |
|---|---|
| `screenshots/14-01-release-login.png` | halaman login pada build **release** |
| `screenshots/14-02-release-feed.png` | feed pengumuman setelah login di build release |
| `screenshots/14-03-after-crash-relaunch.png` | aplikasi yang dibuka ulang setelah crash uji (Crashlytics mengunggah laporan) |

## Cara menjalankan

```bash
cd campus_notify
flutter pub get
flutter analyze
flutter test
flutter build apk --release          # butuh android/key.properties (tidak di repo)
flutter build appbundle --release
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb logcat -d | grep -i crashlytics
```

## Batasan yang disadari

1. AAB minggu ini **belum** ter-obfuscate (dilanjut di Minggu 15).
2. Debug symbols belum diunggah ke Crashlytics
   (`firebase crashlytics:symbols:upload --app <APP_ID> build/symbols`), jadi
   stack trace Dart di dashboard belum tersimbolisasi.
3. Dashboard Firebase (retensi, crash-free rate, funnel) **tidak** diakses →
   tidak ada angka dashboard yang diklaim di laporan ini.
4. Analytics event hanya terverifikasi sebagai "dipanggil" (kode + inisialisasi
   Firebase di logcat); hitungan event di dashboard tidak diukur.
