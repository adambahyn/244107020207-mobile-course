# Release Report — campus_notify 1.2.0+3 (Minggu 14)

Lingkup: `14-week-14-deployment-monitoring/campus_notify`, branch `develop`,
versi `1.2.0+3` (`versionName=1.2.0`, `versionCode=3`).

## 1. Artefak rilis

| Artefak | Path | Ukuran | Waktu build |
|---|---|---|---|
| APK release | `build/app/outputs/flutter-apk/app-release.apk` | 54.472.169 B (51,9 MB) | 2026-12-15 12:55 |
| AAB release | `build/app/outputs/bundle/release/app-release.aab` | 54.248.412 B (51,7 MB) | 2026-12-15 13:00 |

Perintah:

```bash
flutter build apk --release        # Kotlin compile + Dart AOT ~5 menit
flutter build appbundle --release # Gradle task 'bundleRelease' 284,4 detik
```

Build rilis tanpa `--obfuscate` (obfuscation+symbols dibahas di Minggu 15).
Percobaan pertama `bundleRelease` terhenti karena resolusi dependensi
`guava-31.1-android` gagal (jaringan); setelah dipastikan
`https://repo.maven.apache.org/.../guava-31.1-android.jar` menjawab HTTP 200,
build diulang dan berhasil.

## 2. Signing rilis

- Keystore: `C:/Users/adamb/keys/campus_notify-release.jks` (di luar repo), alias
  `campus_notify`, RSA 2048, validitas 10000 hari.
- `android/key.properties` (path + password) di-ignore oleh git
  (`android/.gitignore:12`), terverifikasi dengan `git check-ignore -v`.
- `android/app/build.gradle.kts` memakai key rilis hanya bila
  `key.properties` ada; tanpa itu jatuh ke debug key agar `flutter run` tetap
  jalan untuk kontributor lain.

Bukti sertifikat:

```
$ keytool -printcert -jarfile app-release.aab
Owner: CN=Adam Bahy Maulana, OU=JTI Polinema, O=Polinema, L=Malang, C=ID
Valid from: Tue Dec 15 12:31:12 WIB 2026 until: Sat May 02 12:31:12 WIB 2054
SHA256: 6D:E1:C1:62:5A:71:3A:A8:D6:C2:0C:D2:53:3D:27:C8:61:DA:36:1B:F6:DB:E5:39:FA:49:E3:C1:1C:E5:1A:9E
```

Bukti lengkap: [`signature-evidence.txt`](signature-evidence.txt).

## 3. Distribusi

### 3.1 Yang benar-benar dilakukan

Rilis dipasang sebagai artefak `app-release.apk` pada perangkat uji
(Infinix X6851, `121512545B015596`, Android 13):

```
$ adb install -r build/app/outputs/flutter-apk/app-release.apk
Success
$ adb shell dumpsys package com.example.campus_notify | grep versionName
    versionCode=3 minSdk=24 targetSdk=36
    versionName=1.2.0
```

Verifikasi fungsional pada build **release** (bukan debug): login
`mahasiswa.test@example.ac.id` → feed tampil (`content-desc`: `Campus Notify`,
`Asisten AI`, `Cari pengumuman`, `Keluar`), screenshot di
`screenshots/14-01-release-login.png`, `14-02-release-feed.png`.

### 3.2 Yang tidak bisa dilakukan di lingkungan ini

| Jalur distribusi | Status | Alasan |
|---|---|---|
| Google Play Internal Testing | **tidak dijalankan** | tidak ada akun Play Console / service account JSON, dan kebijakan Play memerlukan upload AAB oleh pemilik akun |
| Firebase App Distribution | **tidak dijalankan** | `firebase` CLI tidak terpasang dan tidak ada akses proyek Firebase |
| `flutter build ipa` (App Store) | **tidak dijalankan** | butuh macOS + Xcode + sertifikat Apple |

Langkah yang sudah disiapkan untuk menempuh jalur Play (supaya reviewer bisa
melanjutkan):

```bash
# 1. upload AAB ke Internal testing
#    Play Console > Testing > Internal testing > Create new release > upload
#    build/app/outputs/bundle/release/app-release.aab
# 2. tambahkan tester (daftar email), bagikan opt-in URL
# 3. promosi ke Closed/Open testing setelah lolos review (1-3 hari)
#
# Alternatif cepat tanpa Play: Firebase App Distribution
npm i -g firebase-tools
firebase login
firebase appdistribution:distribute build/app/outputs/flutter-apk/app-release.apk \
  --app <APP_ID> --groups internal-testers
```

## 4. Monitoring produksi

### 4.1 Kode (`lib/core/monitoring.dart`)

```dart
static void install() {
  final prior = FlutterError.onError;
  FlutterError.onError = (details) {
    prior?.call(details);
    crashlytics.recordFlutterFatalError(details);   // fatal Dart
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    crashlytics.recordError(error, stack, fatal: false); // async non-fatal
    return true;
  };
}
```

- `Monitoring.logEvent('login_success', {'method': 'email'})` di
  `lib/features/auth/presentation/pages/login_page.dart:37` — hanya nama event
  dan metode, tanpa email/NIM.
- `Monitoring.logError(error, stack, context: ...)` untuk error non-fatal
  lapisan data; kegagalan Analytics tidak pernah menjatuhkan aplikasi.

Dependensi: `firebase_crashlytics ^5.4.1`, `firebase_analytics ^12.6.1`
(SDK native Crashlytics **20.1.1**, terlihat di logcat).

### 4.2 Bukti di perangkat (release build)

```
$ adb logcat -d | grep -E "FirebaseApp|FirebaseCrashlytics"
I FirebaseApp: Device unlocked: initializing all Firebase APIs for app [DEFAULT]
I FirebaseCrashlytics: Initializing Firebase Crashlytics 20.1.1 for com.example.campus_notify
I FirebaseInitProvider: FirebaseApp initialization successful
I FirebaseCrashlytics: Saved version control info
```

Uji crash nyata:

```
$ adb shell am crash com.example.campus_notify      # crash disengaja
I CrashlyticsWork: handle Crash: ... crash_type = crash, appVersionName = 1.2.0, stack = 'android.app.RemoteServiceException$CrashedByAdbException: shell-induced crash'
# aplikasi dibuka ulang:
I FirebaseCrashlytics: Initializing Firebase Crashlytics 20.1.1 ...
I CctTransportBackend: Making request to: https://crashlyticsreports-pa.googleapis.com/v1/firelog/legacy/batchlog
I CctTransportBackend: Status Code: 200
```

`Status Code: 200` berarti laporan crash **terkirim**; selain itu terlihat
permintaan ke `firebaselogging-pa.googleapis.com` untuk Analytics. Artinya
integrasi Crashlytics + Analytics hidup pada build rilis.

Yang tidak bisa ditampilkan: **dashboard** Crashlytics/Analytics (proyek
Firebase tidak dapat diakses dari lingkungan pengerjaan; tidak ada
`firebase`/`gcloud`). Tidak ada angka retensi/crash-free rate yang diklaim di
laporan ini karena tidak diukur.

Log debug tidak bocor pada build rilis: `adb logcat -d -s flutter:V` hanya
menampilkan satu baris dari engine (Impeller), tidak ada output aplikasi —
bukti di [`monitoring-evidence.txt`](monitoring-evidence.txt).

## 5. Checklist rilis

| Butir | Status |
|---|---|
| `flutter analyze` bersih | ya — `No issues found! (ran in 110.2s)` |
| `flutter test` lulus | ya — 49 uji (`00:53 +49: All tests passed!`) |
| Versi dinaikkan | ya — `1.2.0+3` |
| Signing rilis, bukan debug | ya — sertifikat `CN=Adam Bahy Maulana` |
| Keystore di luar repo | ya — `C:/Users/adamb/keys/`, `key.properties` di-ignore |
| Crash reporting aktif | ya — Crashlytics 20.1.1, laporan terkirim (HTTP 200) |
| Analytics dengan event aman | ya — hanya `login_success` + parameter `method` |
| Izin minimum | ya — `INTERNET`, `POST_NOTIFICATIONS`, `VIBRATE` (untuk notifikasi); tidak ada izin lokasi/kontak/penyimpanan |
| Distribusi ke tester | sebagian — sideload `adb install` di perangkat uji; Play/FAD tidak tersedia |

## 6. Risiko yang masih terbuka

1. **AAB tanpa obfuscation** pada minggu ini (ditutup di Minggu 15).
2. **Debug symbols tidak diunggah** ke Crashlytics, sehingga stack trace rilis
   Dart belum tersimbolisasi di dashboard. Perintah yang diperlukan:
   `firebase crashlytics:symbols:upload --app <APP_ID> build/symbols`.
3. **Service account Play** belum ada → upload otomatis Play belum bisa
   dijalankan dari CI.
